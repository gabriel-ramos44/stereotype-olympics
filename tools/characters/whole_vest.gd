extends "res://tools/characters/whole_long.gd"
## Open vest over a long tunic, loose trousers and sandals.
const Turban = preload("res://tools/characters/long_vest.gd")
## The scan stands forward of the rig. Every line below is measured after this.
var forward := 0.10
## Below this height, thighs hidden by the tunic take the trousers. Zero skips it.
var thigh_top := 1.34
## Extra pieces after those of the base profile. Hidden faces are not built.
const SLEEVES := 4
const HIDDEN := 5

func _init() -> void:
	arm_top = 1.90
	waist_cut = 0.954
	shoe_cut = 0.36
	# Narrowest ring between the clothes and the beard.
	crease = [Vector3(0,2.390,0.249),Vector3(15,2.416,0.249),Vector3(30,2.446,0.247),
		Vector3(45,2.478,0.245),Vector3(60,2.502,0.240),Vector3(75,2.522,0.229),Vector3(90,2.527,0.218),
		Vector3(105,2.523,0.201),Vector3(120,2.518,0.188),Vector3(135,2.508,0.171),
		Vector3(150,2.494,0.163),Vector3(180,2.478,0.163)]
	collar_front = Vector3(0,2.390,0.179)
	collar_back = Vector3(0,2.478,-0.233)

# Same steps as the base, plus a real edge between the vest and the sleeves.
# A painted one turns jagged where the armpit stretches.
func dress(outfit: Outfit) -> void:
	wind_turban(outfit)
	weights.hip_blend = Vector2(0.91,1.30)
	for i in source_points.size():
		source_points[i].z -= forward
	shell = Shell.new(source_points,triangles,ceiling,arm_top)
	shell.keep_marked(shell.flood(shell.seam(collar_line,collar_front,collar_back),func(p): return p.y<1.6))
	shell.keep_largest()
	shell.split(cuff_line,shell.on_arm)
	shell.split(armhole_line,func(a,b,c): return beside_arm((shell.points[a]+shell.points[b]+shell.points[c])/3.0,shell.on_arm(a,b,c)))
	cut_layers()
	shell.connect_faces()
	shell.measure_thumbs()
	shell.relax(shell.border([],func(_a,b,p): return b<0 and p.y>2.2),30)
	var parts := PackedInt32Array()
	for i in range(0,shell.faces.size(),3):
		parts.append(part_of(shell.center(i),shell.on_arm(shell.faces[i],shell.faces[i+1],shell.faces[i+2])))
	var armhole := shell.border(parts,func(a,b,_p): return b>=0 and a+b==Piece.SHIRT+SLEEVES)
	shell.relax(armhole,40)
	var trunk := PackedVector3Array()
	for p in shell.points:
		var q := settle(p,false)
		q.y = minf(q.y,2.46)
		trunk.append(q)
	var field := shell.bind(weights,trunk,shell.points,spread)
	for i in shell.points.size():
		shell.points[i] = settle(shell.points[i],shell.arm[i]!=0)
		field[i] = Shell.steady(weights,shell.points[i],field[i])
	shell.relax_weights(armhole,field,120)
	for i in field.size():
		if shell.points[i].y>1.75:
			field[i] = four_bones(field[i],1.0-smoothstep(0.03,0.13,absf(absf(shell.points[i].x)-0.44)))
	adjust(field,parts)
	var before := shell.faces.size()
	shell.roll_edges(tuck_collar,func(p): return p.y>2.2,field)
	for i in range(before,shell.faces.size(),3):
		parts.append(Piece.SHIRT)
	var pieces := shell.build(field,parts,HIDDEN)
	outfit.shirt = join(pieces[Piece.SHIRT],pieces[SLEEVES])
	outfit.shorts = pieces[Piece.PANTS]
	outfit.footwear = pieces[Piece.SHOES]
	outfit.limbs = pieces[Piece.HANDS]
	tuck_neck()
	outfit.exposed_body = uncovered()

# Extra cuts between garments of different colours.
func cut_layers() -> void:
	shell.split(hem_line,shell.off_arm)

# Positive on the tunic. The trousers also show inside the side slits.
func hem_line(p: Vector3) -> float:
	var angle := rad_to_deg(atan2(absf(p.x),p.z))
	var slit := minf(1.056-p.y,minf(0.515-Vector2(p.x,p.z).length(),0.009*(10.0-absf(angle-67.0))))
	return minf(p.y-waist_cut,-slit)

# Only four bones are kept per vertex. Fade the others out first, or the one
# that is dropped changes from vertex to vertex and leaves steps on the edge.
static func four_bones(w: Dictionary, amount: float) -> Dictionary:
	var values := w.values()
	values.sort()
	values.reverse()
	if values.size()<5 or values[4]<=0.0:
		return w
	var result := {}
	for joint in w:
		if w[joint]>values[4]*amount:
			result[joint] = w[joint]-values[4]*amount
	return result

# One mesh with a hard edge. The painter reads the sleeves from the red channel.
static func join(vest: ArrayMesh, sleeves: ArrayMesh) -> ArrayMesh:
	var data := vest.surface_get_arrays(0)
	var other := sleeves.surface_get_arrays(0)
	var count: int = data[Mesh.ARRAY_VERTEX].size()
	var marks := PackedColorArray()
	marks.resize(count+other[Mesh.ARRAY_VERTEX].size())
	for i in marks.size():
		marks[i] = Color.BLACK if i<count else Color.RED
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	for i in other[Mesh.ARRAY_INDEX]:
		index.append(i+count)
	for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
		data[channel] = data[channel]+other[channel]
	data[Mesh.ARRAY_TANGENT] = null
	data[Mesh.ARRAY_COLOR] = marks
	data[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

# Positive on the sleeve. Under the arm it leaves the crease for the sleeve side.
func armhole_line(p: Vector3) -> float:
	return absf(p.x)-lerpf(0.452,0.415,smoothstep(1.92,2.10,p.y))

# Below the armpit the vest is as wide as that line.
func beside_arm(p: Vector3, on_arm: bool) -> bool:
	return on_arm or p.y>arm_top-0.06

func part_of(center: Vector3, on_arm: bool) -> int:
	var part := super.part_of(center,on_arm)
	if part==Piece.SHIRT and not on_arm and hem_line(center)<0.0:
		part = Piece.PANTS
	return SLEEVES if part==Piece.SHIRT and beside_arm(center,on_arm) and armhole_line(center)>0.0 else part

# The approved turban and its tail, unchanged.
func wind_turban(outfit: Outfit) -> void:
	var old := Turban.new()
	# That profile reshapes the body it receives.
	old.body = body.duplicate(true)
	old.anatomy = anatomy
	old.weights = weights
	old.source_points = source_points
	old.triangles = triangles
	var look := Outfit.new()
	old.dress(look)
	outfit.accessories.append_array(look.accessories)

# The beard overhangs the collar at the same height, so stay near the neck.
func collar_line(p: Vector3) -> float:
	var flat := Vector2(absf(p.x),p.z+forward-0.03)
	var ring := Shell.sample(crease,rad_to_deg(atan2(flat.x,flat.y)))
	return absf(p.y-ring.y)+maxf(0.0,flat.length()-ring.z-0.01)

func cuff_line(p: Vector3) -> float:
	return p.y-1.573-0.50*(absf(p.x)-0.80)-0.65*(p.z-0.13)

func spread(p: Vector3, on_arm: bool) -> float:
	return 0.6*(smoothstep(1.69,1.83,p.y) if on_arm else smoothstep(1.40,1.52,p.y))

func settle(p: Vector3, on_arm: bool) -> Vector3:
	var limb := 1.0-smoothstep(1.66,arm_top,p.y) if on_arm else 0.0
	var shoulder := smoothstep(1.88,2.3,p.y)
	var calf := (1.0-smoothstep(0.42,1.24,p.y))*(1.0-limb)
	var neck := smoothstep(2.25,2.42,p.y)*(1.0-smoothstep(0.25,0.42,absf(p.x)))
	p.x *= 1.0+0.045*shoulder+0.07*neck
	p.z = lerpf(lerpf(p.z*0.95+0.025,p.z*1.14+0.041,neck),p.z,limb)-0.015*calf
	# Lift the hem toward the hips, so it follows the pelvis.
	p.y += 0.09*shoulder+0.065*(1.0-smoothstep(0.0,0.31,absf(p.y-0.98)))*(1.0-limb)
	return p

func adjust(field: Array[Dictionary], parts: PackedInt32Array) -> void:
	share_middle(field)
	# A deep bend pushes the hidden layers through the tunic. Drop the lining
	# above its hem, except at the slits, and the seat of the trousers under the back.
	for i in range(0,shell.faces.size(),3):
		var p := shell.center(i)
		if p.y<1.07 or p.y>1.42 or shell.on_arm(shell.faces[i],shell.faces[i+1],shell.faces[i+2]):
			continue
		var out := Vector3(p.x,0,p.z).normalized()
		if (absf(p.x)<0.38 and shell.facing(i).dot(out)< -0.5) or (p.z< -0.05 and p.y>1.13 and covered(p,out)):
			parts[i/3] = HIDDEN
	if thigh_top>0.0:
		dye_thighs(parts)

# The thighs under the tunic show when a leg lifts the hem.
func dye_thighs(parts: PackedInt32Array) -> void:
	var owners := {}
	var open: Array[int] = []
	var dyed := {}
	for i in range(0,shell.faces.size(),3):
		var p := shell.center(i)
		if parts[i/3]!=Piece.SHIRT or p.y>thigh_top or shell.on_arm(shell.faces[i],shell.faces[i+1],shell.faces[i+2]):
			continue
		for k in 3:
			var key := Shell.edge_key(shell.faces[i+k],shell.faces[i+(k+1)%3])
			if not owners.has(key):
				owners[key] = []
			owners[key].append(i)
		var out := Vector3(p.x,0,p.z).normalized()
		if shell.facing(i).dot(out)>-0.2 and covered(p,out):
			dyed[i] = true
		else:
			open.append(i)
	# Fill single triangles left between the legs.
	for step in 6:
		var added: Array[int] = []
		for i in open:
			var count := 0
			for k in 3:
				count += int(owners[Shell.edge_key(shell.faces[i+k],shell.faces[i+(k+1)%3])].any(func(j): return j!=i and dyed.has(j)))
			if count>1 and not dyed.has(i):
				added.append(i)
		for i in added:
			dyed[i] = true
	for i in dyed:
		parts[i/3] = Piece.PANTS

func covered(p: Vector3, out: Vector3) -> bool:
	for i in range(0,shell.faces.size(),3):
		var a := shell.points[shell.faces[i]]
		# The hands rest beside the hips.
		if shell.arm[shell.faces[i]]:
			continue
		if absf(a.y-p.y)<0.15 and a.distance_squared_to(p)<0.09 and Geometry3D.segment_intersects_triangle(p+out*0.012,p+out*0.2,a,shell.points[shell.faces[i+1]],shell.points[shell.faces[i+2]])!=null:
			return true
	return false

func neck_skin(p: Vector3) -> bool:
	return p.y>2.5 or (p.y>2.42 and absf(p.x)<0.21)

# Rise inside the neck, or a bent head shows its hollow behind the collar.
func tuck_collar(p: Vector3) -> Vector3:
	return Vector3(p.x*0.45,p.y+0.06,(p.z+0.01)*0.45-0.01)

# Drop single triangles that hang from the edge of the neck skin.
func uncovered() -> ArrayMesh:
	super.uncovered()
	var vertices: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = body[Mesh.ARRAY_INDEX]
	for step in 3:
		var shared := {}
		for i in index.size():
			var key := skin_edge(vertices,index,i)
			shared[key] = shared.get(key,0)+1
		var kept := PackedInt32Array()
		for i in range(0,index.size(),3):
			var open := 0
			for k in 3:
				open += int(shared[skin_edge(vertices,index,i+k)]==1)
			if open<2 or vertices[index[i]].y>2.62:
				kept.append_array(index.slice(i,i+3))
		index = kept
	# Slim the hidden start of the neck, which leans out over the collar.
	for i in vertices.size():
		var p := vertices[i]
		var amount := 0.14*smoothstep(2.40,2.47,p.y)*(1.0-smoothstep(2.50,2.60,p.y))*(1.0-smoothstep(-0.02,0.08,p.z))
		vertices[i] = Vector3(p.x*(1.0-amount),p.y,p.z*(1.0-amount))
	body[Mesh.ARRAY_VERTEX] = vertices
	body[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,body)
	return mesh

# By position, since the skin repeats vertices along its texture seams.
static func skin_edge(vertices: PackedVector3Array, index: PackedInt32Array, i: int) -> Array:
	var a := Vector3i((vertices[index[i]]*20000.0).round())
	var b := Vector3i((vertices[index[i-2 if i%3==2 else i+1]]*20000.0).round())
	return [a,b] if a<b else [b,a]
# Share the middle of the tunic between both thighs, or it tears down the front.
func share_middle(field: Array[Dictionary]) -> void:
	var left := weights.bone_names.find("LeftUpLeg")
	var right := weights.bone_names.find("RightUpLeg")
	for i in field.size():
		var p := shell.points[i]
		if shell.arm[i] or p.y<0.86 or p.y>1.40 or absf(p.x)>0.27:
			continue
		var total: float = field[i].get(left,0.0)+field[i].get(right,0.0)
		if total<=0.0:
			continue
		var even := (1.0-smoothstep(0.0,0.22,absf(p.x)))*smoothstep(0.86,1.04,p.y)
		for joint in [left,right]:
			field[i][joint] = lerpf(field[i].get(joint,0.0),total*0.5,even)
