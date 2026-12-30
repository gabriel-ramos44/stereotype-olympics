extends RefCounted
## Offline. A donor GLB kept as one welded surface, with arms bound to the rig.
## Materials split along shared vertices, so animated seams cannot open.
const Weights = preload("res://tools/base15_weights.gd")
const ELBOW := Vector3(0.701,1.909,0.012)
const WRIST := Vector3(0.871,1.518,0.172)
const KNUCKLES := Vector3(0.887,1.287,0.271)
var points := PackedVector3Array()
var faces := PackedInt32Array()
var neighbors: Array[PackedInt32Array] = []
var arm := PackedByteArray()
var thumb := PackedFloat32Array()
var arm_top: float
## Optional surface normals for edges that meet another mesh, as [normal, amount].
var joined := {}

func _init(source: PackedVector3Array, triangles: PackedInt32Array, ceiling: float, armpit: float) -> void:
	arm_top = armpit
	var ids := {}
	var remap := PackedInt32Array()
	for p in source:
		var key := Vector3i((p*20000.0).round())
		if not ids.has(key):
			ids[key] = points.size()
			points.append(p)
		remap.append(ids[key])
	for i in range(0,triangles.size(),3):
		var tri := [remap[triangles[i]],remap[triangles[i+1]],remap[triangles[i+2]]]
		var center := (points[tri[0]]+points[tri[1]]+points[tri[2]])/3.0
		# Some scans have stray threads that tie the hands to the legs.
		var longest := 0.0
		for k in 3:
			longest = maxf(longest,points[tri[k]].distance_to(points[tri[(k+1)%3]]))
		if longest<=0.26 and center.y<=ceiling and tri[0]!=tri[1] and tri[1]!=tri[2] and tri[2]!=tri[0]:
			faces.append_array(tri)
	connect_faces()
	select_arms()

func connect_faces() -> void:
	neighbors.clear()
	neighbors.resize(points.size())
	for i in range(0,faces.size(),3):
		for k in 3:
			var a := faces[i+k]
			var b := faces[i+(k+1)%3]
			if not neighbors[a].has(b):
				neighbors[a].append(b)
			if not neighbors[b].has(a):
				neighbors[b].append(a)

# The thumbs overlap the hips in projection, so follow the surface instead.
func select_arms() -> void:
	arm.resize(points.size())
	var stack: Array[int] = []
	for i in points.size():
		if absf(points[i].x)>0.85 and points[i].y<1.6 and points[i].y>1.0:
			stack.append(i)
	while not stack.is_empty():
		var i: int = stack.pop_back()
		if arm[i] or points[i].y>=arm_top:
			continue
		assert(absf(points[i].x)>0.45,"Arm selection reached the trunk")
		arm[i] = 1
		for j in neighbors[i]:
			stack.append(j)

func on_arm(a: int, b: int, c: int) -> bool:
	return arm[a]!=0 and arm[b]!=0 and arm[c]!=0

func off_arm(a: int, b: int, c: int) -> bool:
	return arm[a]==0 and arm[b]==0 and arm[c]==0

# Insert shared vertices where the line crosses the selected faces.
func split(line: Callable, selected: Callable) -> void:
	var cuts := {}
	var result := PackedInt32Array()
	for i in range(0,faces.size(),3):
		var ids := [faces[i],faces[i+1],faces[i+2]]
		if not selected.call(ids[0],ids[1],ids[2]):
			result.append_array(ids)
			continue
		var poly := {true:[],false:[]}
		for k in 3:
			var a: int = ids[k]
			var b: int = ids[(k+1)%3]
			var da: float = line.call(points[a])
			var db: float = line.call(points[b])
			poly[da>=0.0].append(a)
			if (da>=0.0) == (db>=0.0):
				continue
			var key := Vector2i(mini(a,b),maxi(a,b))
			if not cuts.has(key):
				cuts[key] = points.size()
				points.append(crossing(line,points[a],points[b],da,db))
				arm.append(arm[a] & arm[b])
			poly[true].append(cuts[key])
			poly[false].append(cuts[key])
		for side in poly.values():
			for k in range(2,side.size()):
				result.append_array([side[0],side[k-1],side[k]])
	faces = result

func crossing(line: Callable, a: Vector3, b: Vector3, da: float, db: float) -> Vector3:
	var p := a.lerp(b,da/(da-db))
	if absf(line.call(p))<0.000005:
		return p
	# Curved lines need a search along the edge.
	var low := a if da<0.0 else b
	var high := b if da<0.0 else a
	for step in 18:
		p = (low+high)*0.5
		if line.call(p)<0.0:
			low = p
		else:
			high = p
	return high

func keep(inside: Callable) -> void:
	var result := PackedInt32Array()
	for i in range(0,faces.size(),3):
		if inside.call(center(i),on_arm(faces[i],faces[i+1],faces[i+2])):
			result.append_array(faces.slice(i,i+3))
	faces = result

# Drop islands left by the neck cut, such as the donor chin.
func keep_largest() -> void:
	connect_faces()
	var group := PackedInt32Array()
	group.resize(points.size())
	group.fill(-1)
	var best := -1
	var record := 0
	for start in points.size():
		if group[start]>=0 or neighbors[start].is_empty():
			continue
		var count := 0
		var stack: Array[int] = [start]
		while not stack.is_empty():
			var i: int = stack.pop_back()
			if group[i]>=0:
				continue
			group[i] = start
			count += 1
			for j in neighbors[i]:
				stack.append(j)
		if count>record:
			record = count
			best = start
	var result := PackedInt32Array()
	for i in range(0,faces.size(),3):
		if group[faces[i]]==best:
			result.append_array(faces.slice(i,i+3))
	faces = result

static func sample(curve: Array[Vector3], angle: float) -> Vector3:
	for i in range(1,curve.size()):
		if angle<=curve[i].x:
			return curve[i-1].lerp(curve[i],inverse_lerp(curve[i-1].x,curve[i].x,angle))
	return curve[-1]

# Positive on the collar. The crease lists angle from the front, height and
# radius where cloth meets neck. The rim lists angle and the top of the collar.
static func neckline(p: Vector3, crease: Array[Vector3], rim: Array[Vector3]) -> float:
	var flat := Vector2(absf(p.x),p.z-0.03)
	var angle := rad_to_deg(atan2(flat.x,flat.y))
	var fold := sample(crease,angle)
	# The collar leans outward above the crease while the neck stays inside it.
	var outside := flat.length()-fold.z-0.25*(p.y-fold.y)
	outside += 0.2*smoothstep(crease[-1].x-10.0,crease[-1].x,angle)
	return minf(outside,sample(rim,angle).y-p.y)

# Raised arms must not lift the collar. Only the cloth changes: the exposed body
# keeps the shared Base15 weights.
static func steady(weights: Weights, p: Vector3, w: Dictionary) -> Dictionary:
	var amount := smoothstep(2.28,2.42,p.y)*(1.0-smoothstep(0.25,0.40,absf(p.x)))
	if amount<=0.0:
		return w
	var result := {}
	var moved := 0.0
	for joint in w:
		var label := weights.bone_names[joint]
		var part: float = w[joint]*amount if "Arm" in label or "Shoulder" in label else 0.0
		result[joint] = w[joint]-part
		moved += part
	var chest := weights.bone_names.find("UpperChest")
	assert(chest>=0)
	result[chest] = result.get(chest,0.0)+moved
	return result

# Sink the start of that slope, which still follows the arms inside the collar.
static func sink_slope(p: Vector3) -> Vector3:
	var amount := smoothstep(0.13,0.21,absf(p.x))*(1.0-smoothstep(2.50,2.57,p.y))*smoothstep(2.20,2.32,p.y)
	return Vector3(p.x*(1.0-0.16*amount),p.y-0.045*amount,p.z*(1.0-0.10*amount))

# Base15 shoulder slope under the collar. It rises through the cloth with the arm.
static func under_collar(a: Vector3, b: Vector3, c: Vector3) -> bool:
	for p in [a,b,c]:
		if p.y<2.58 and absf(p.x)>0.235:
			return true
	return false

func center(i: int) -> Vector3:
	return (points[faces[i]]+points[faces[i+1]]+points[faces[i+2]])/3.0

# Closed loop of mesh edges that follows the sculpted crease nearest to a guide
# line. It passes by two opposite anchors, one path on each side of them.
func seam(line: Callable, from: Vector3, to: Vector3) -> Dictionary:
	var sides := {}
	for i in range(0,faces.size(),3):
		for k in 3:
			var key := edge_key(faces[i+k],faces[i+(k+1)%3])
			if not sides.has(key):
				sides[key] = []
			sides[key].append(i)
	var crease := {}
	var fold := PackedFloat32Array()
	fold.resize(points.size())
	for key: Vector2i in sides:
		var pair: Array = sides[key]
		if pair.size()!=2:
			continue
		var n := facing(pair[0])
		var bend := n.angle_to(facing(pair[1]))
		if (center(pair[1])-center(pair[0])).dot(n)>0.0:
			crease[key] = clampf(bend/0.7,0.0,1.0)
			fold[key.x] = maxf(fold[key.x],crease[key])
			fold[key.y] = maxf(fold[key.y],crease[key])
	var ends := [-1,-1]
	for e in 2:
		var record := INF
		for i in points.size():
			var d := points[i].distance_to([from,to][e])
			if d<0.10 and not neighbors[i].is_empty() and d-0.05*fold[i]<record:
				record = d-0.05*fold[i]
				ends[e] = i
		assert(ends[e]>=0,"No surface near the seam anchor")
	var across := (points[ends[1]]-points[ends[0]]).cross(Vector3.UP).normalized()
	var loop := {}
	for side in [-1.0,1.0]:
		var cost := {ends[0]:0.0}
		var previous := {}
		var closed := {}
		var open := {ends[0]:true}
		while not open.is_empty() and not closed.has(ends[1]):
			var i := -1
			for j in open:
				if i<0 or cost[j]<cost[i]:
					i = j
			open.erase(i)
			closed[i] = true
			for j in neighbors[i]:
				var stray := absf(line.call(points[j]))
				if closed.has(j) or stray>0.13 or (points[j]-points[ends[0]]).dot(across)*side<-0.012:
					continue
				var step: float = points[i].distance_to(points[j])*(1.04-crease.get(edge_key(i,j),0.0))*(1.0+pow(stray/0.05,2.0))
				if cost[i]+step<cost.get(j,INF):
					cost[j] = cost[i]+step
					previous[j] = i
					open[j] = true
		assert(closed.has(ends[1]),"The seam did not close")
		var at: int = ends[1]
		while at!=ends[0]:
			loop[edge_key(at,previous[at])] = true
			at = previous[at]
	return loop

static func edge_key(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a,b),maxi(a,b))

func facing(i: int) -> Vector3:
	var a := points[faces[i]]
	return (points[faces[i+2]]-a).cross(points[faces[i+1]]-a).normalized()

# Mark every face connected to the starting ones without crossing a seam.
func flood(loop: Dictionary, start: Callable) -> PackedByteArray:
	var owners := {}
	var stack: Array[int] = []
	for i in range(0,faces.size(),3):
		if start.call(center(i)):
			stack.append(i)
		for k in 3:
			var key := edge_key(faces[i+k],faces[i+(k+1)%3])
			if not owners.has(key):
				owners[key] = []
			owners[key].append(i)
	var result := PackedByteArray()
	result.resize(faces.size()/3)
	while not stack.is_empty():
		var i: int = stack.pop_back()
		if result[i/3]:
			continue
		result[i/3] = 1
		for k in 3:
			var key := edge_key(faces[i+k],faces[i+(k+1)%3])
			if not loop.has(key):
				stack.append_array(owners[key])
	return result

func keep_marked(marks: PackedByteArray) -> void:
	var result := PackedInt32Array()
	for i in range(0,faces.size(),3):
		if marks[i/3]:
			result.append_array(faces.slice(i,i+3))
	faces = result
	connect_faces()

# Edges open to the air, or shared by two different materials.
func border(parts: PackedInt32Array, selected: Callable) -> Array[Vector2i]:
	var owner := {}
	for i in faces.size():
		owner[Vector2i(faces[i],faces[i-2 if i%3==2 else i+1])] = parts[i/3] if parts else 0
	var result: Array[Vector2i] = []
	for edge: Vector2i in owner:
		var other: int = owner.get(Vector2i(edge.y,edge.x),-1)
		if other!=owner[edge] and (other<0 or edge.x<edge.y) and selected.call(owner[edge],other,points[edge.x]):
			result.append(edge)
	return result

# A cut inherits the noise of the triangles it crosses. Smooth that line and
# let the surrounding cloth follow, so no triangle folds over.
func relax(edges: Array[Vector2i], steps: int) -> void:
	var line := {}
	for edge in edges:
		for pair in [[edge.x,edge.y],[edge.y,edge.x]]:
			if not line.has(pair[0]):
				line[pair[0]] = []
			line[pair[0]].append(pair[1])
	var place := {}
	for i in line:
		place[i] = points[i]
	for step in steps:
		var next := {}
		for i in line:
			var mean := Vector3.ZERO
			for j in line[i]:
				mean += place[j]
			next[i] = place[i].lerp(mean/line[i].size(),0.5) if line[i].size()>1 else place[i]
		place = next
	var shift := {}
	for i in line:
		shift[i] = place[i]-points[i]
	for ring in 8:
		var next := shift.duplicate()
		for i in shift:
			for k in neighbors[i]:
				if line.has(k) or next.has(k) and not shift.has(k):
					continue
				var mean := Vector3.ZERO
				for j in neighbors[k]:
					mean += shift.get(j,Vector3.ZERO)
				next[k] = mean/neighbors[k].size()
		shift = next
	for i in shift:
		points[i] += shift[i]

# Flatten small relief. The callable gives the strength at each point.
func smooth(strength: Callable, steps: int) -> void:
	for step in steps:
		var next := points.duplicate()
		for i in points.size():
			var amount: float = strength.call(points[i])
			if amount<=0.0 or neighbors[i].is_empty():
				continue
			var mean := Vector3.ZERO
			for j in neighbors[i]:
				mean += points[j]
			next[i] = points[i].lerp(mean/neighbors[i].size(),amount)
		points = next

# Even out the weights along a seam, then blend the cloth and skin beside it.
# Otherwise a line that is smooth at rest turns jagged when the joint bends.
func relax_weights(edges: Array[Vector2i], field: Array[Dictionary], steps: int) -> void:
	var line := {}
	for edge in edges:
		for pair in [[edge.x,edge.y],[edge.y,edge.x]]:
			if not line.has(pair[0]):
				line[pair[0]] = []
			line[pair[0]].append(pair[1])
	for step in steps:
		var next := {}
		for i in line:
			next[i] = mix_weights(field,i,line[i],0.5)
		for i in next:
			field[i] = next[i]
	var near := {}
	var front: Array = line.keys()
	for ring in 4:
		var wider := []
		for i in front:
			for j in neighbors[i]:
				if not line.has(j) and not near.has(j):
					near[j] = true
					wider.append(j)
		front = wider
	for step in 8:
		var next := {}
		for i in near:
			next[i] = mix_weights(field,i,neighbors[i],0.5)
		for i in next:
			field[i] = next[i]

static func mix_weights(field: Array[Dictionary], i: int, around: Variant, amount: float) -> Dictionary:
	var w := {}
	for joint in field[i]:
		w[joint] = field[i][joint]*(1.0-amount)
	for j in around:
		for joint in field[j]:
			w[joint] = w.get(joint,0.0)+field[j][joint]*amount/around.size()
	return w

# Return open edges toward the skin, sharing the weights of the visible rim.
func roll_edges(inward: Callable, selected: Callable, field: Array[Dictionary]) -> void:
	var directed := {}
	for i in range(0,faces.size(),3):
		for k in 3:
			directed[Vector2i(faces[i+k],faces[i+(k+1)%3])] = true
	var ids := {}
	for edge: Vector2i in directed:
		if directed.has(Vector2i(edge.y,edge.x)) or not selected.call(points[edge.x]):
			continue
		for i in [edge.x,edge.y]:
			if not ids.has(i):
				ids[i] = points.size()
				points.append(inward.call(points[i]))
				arm.append(arm[i])
				field.append(field[i])
		faces.append_array([edge.y,edge.x,ids[edge.x],edge.y,ids[edge.x],ids[edge.y]])

# Distance along the skin from each thumb tip separates it from the fingers.
func measure_thumbs() -> void:
	thumb.resize(points.size())
	thumb.fill(INF)
	for side in [-1.0,1.0]:
		var tip := -1
		for i in points.size():
			if arm[i] and points[i].x*side>0 and points[i].y<1.40:
				if tip<0 or absf(points[i].x)<absf(points[tip].x):
					tip = i
		thumb[tip] = 0.0
		var queue: Array[int] = [tip]
		while not queue.is_empty():
			var i: int = queue.pop_front()
			for j in neighbors[i]:
				var d := thumb[i]+points[i].distance_to(points[j])
				if d<0.45 and d<thumb[j]-0.00001:
					thumb[j] = d
					queue.append(j)

func arm_field(p: Vector3, tip_distance: float) -> Dictionary:
	var side := "Left" if p.x>0 else "Right"
	p.x = absf(p.x)
	var lower := (WRIST-ELBOW).normalized()
	var bend := (lower+Vector3(0.265,-0.41,0.012).normalized()).normalized()
	var fingers := (KNUCKLES-WRIST).normalized()
	var fore := smoothstep(-0.15,0.15,(p-ELBOW).dot(bend))
	var hand := smoothstep(-0.12,0.075,(p-WRIST).dot((lower+fingers).normalized()))
	var reach := (p-WRIST).dot(fingers)
	var digit := 1.0-smoothstep(0.13,0.29,tip_distance)
	var first := smoothstep(0.10,0.25,reach)*(1.0-digit)
	var second := smoothstep(0.23,0.35,reach)*(1.0-digit)
	return {side+"Arm":1.0-fore,side+"ForeArm":fore*(1.0-hand),
		side+"Hand":fore*hand*(1.0-digit)*(1.0-first),side+"HandThumb1":fore*hand*digit,
		side+"HandIndex1":fore*hand*first*(1.0-second),side+"HandIndex2":fore*hand*first*second}

# Pass fitted trunk and arm positions. The spread callable sets the smoothing
# strength for each vertex, along connected cloth only.
func bind(weights: Weights, trunk_at: PackedVector3Array, arm_at: PackedVector3Array, spread: Callable, steps := 12) -> Array[Dictionary]:
	var field: Array[Dictionary] = []
	for i in points.size():
		var p := points[i]
		var w := {}
		if neighbors[i].is_empty():
			field.append(w) # Discarded by a cut.
			continue
		var limb := 1.0 if arm[i] else 0.0
		if not arm[i] and p.y>=arm_top:
			limb = smoothstep(0.48,0.58,absf(p.x))*(1.0-smoothstep(arm_top,2.16,p.y))
		if limb>0.0:
			var parts := arm_field(arm_at[i],thumb[i])
			for label in parts:
				if parts[label]>0.0:
					w[weights.bone_names.find(label)] = parts[label]*limb
		if limb<1.0:
			var q := trunk_at[i]
			var trunk: Dictionary
			if q.y<1.48:
				# Stay on the hip side of the shared field's lateral arm test.
				q.x = clampf(q.x,-0.585,0.585) if q.y>=1.14 else q.x
				trunk = weights.field_suit(q)
			else:
				trunk = weights.transfer(q,Weights.Part.SHIRT)
			var total := 0.0
			for joint in trunk:
				total += trunk[joint]
			for joint in trunk:
				w[joint] = w.get(joint,0.0)+trunk[joint]/total*(1.0-limb)
		field.append(w)
	for step in steps:
		var next: Array[Dictionary] = field.duplicate()
		for i in points.size():
			var amount: float = spread.call(points[i],arm[i]!=0)
			if amount<=0.0 or neighbors[i].is_empty():
				continue
			var w := {}
			for joint in field[i]:
				w[joint] = field[i][joint]*(1.0-amount)
			for j in neighbors[i]:
				for joint in field[j]:
					w[joint] = w.get(joint,0.0)+field[j][joint]*amount/neighbors[i].size()
			next[i] = w
		field = next
	return field

# Normals are computed before splitting, hence they match across materials.
func build(field: Array[Dictionary], parts: PackedInt32Array, count: int) -> Array[ArrayMesh]:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	for i in range(0,faces.size(),3):
		var a := points[faces[i]]
		var n := (points[faces[i+2]]-a).cross(points[faces[i+1]]-a)
		for k in 3:
			normals[faces[i+k]] += n
	for i in joined:
		normals[i] = normals[i].normalized().lerp(joined[i][0],joined[i][1])
	var result: Array[ArrayMesh] = []
	for part in count:
		var ids := {}
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		var verts := PackedVector3Array()
		var dirs := PackedVector3Array()
		var joints := PackedInt32Array()
		var amounts := PackedFloat32Array()
		var index := PackedInt32Array()
		for f in faces.size():
			if parts[f/3]!=part:
				continue
			var i := faces[f]
			if not ids.has(i):
				ids[i] = verts.size()
				verts.append(points[i])
				dirs.append(normals[i].normalized())
				var w := field[i]
				var keys := w.keys()
				keys.sort_custom(func(a,b): return w[a]>w[b])
				var total := 0.0
				for k in mini(4,keys.size()):
					total += w[keys[k]]
				for k in 4:
					joints.append(keys[k] if k<keys.size() else 0)
					amounts.append(w[keys[k]]/total if k<keys.size() else 0.0)
			index.append(ids[i])
		data[Mesh.ARRAY_VERTEX] = verts
		data[Mesh.ARRAY_NORMAL] = dirs
		data[Mesh.ARRAY_BONES] = joints
		data[Mesh.ARRAY_WEIGHTS] = amounts
		data[Mesh.ARRAY_INDEX] = index
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		result.append(mesh)
	return result
