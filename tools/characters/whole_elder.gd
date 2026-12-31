extends "res://tools/characters/whole_turban.gd"
## Turban and long beard of one donor over the clothes of another. The scan with
## the shawl welds it to the arm, so the shawl is rebuilt as a separate band that
## follows the trunk only.
const HEAD := "res://assets/characters/grey_turban15_source.glb"
const AROUND := 72
const ACROSS := 14
## Middle of the band, its direction over the chest and half its width.
const CENTER := Vector3(-0.045,2.04,0.045)
const RISE := Vector3(0.768,0.640,0)
const HALF_WIDTH := 0.165
## The band stops at the armhole, so a raised arm cannot reach it.
const SHOULDER := 0.445

func _init() -> void:
	super._init()
	turban_lift = 0.17

func wind_turban(outfit: Outfit) -> void:
	var clothes := [source_points,triangles]
	var donor := new_donor()
	source_points = donor.source_points
	triangles = donor.triangles
	brim = [Vector3(-180,2.66,0.41),Vector3(-165,2.67,0.42),Vector3(-150,2.69,0.43),Vector3(-135,2.73,0.45),
		Vector3(-120,2.81,0.49),Vector3(-105,2.89,0.50),Vector3(-90,2.98,0.56),Vector3(-75,3.08,0.56),
		Vector3(-60,3.19,0.55),Vector3(-45,3.27,0.51),Vector3(-30,3.35,0.50),Vector3(-15,3.43,0.48),
		Vector3(0,3.46,0.47),Vector3(15,3.38,0.47),Vector3(30,3.30,0.50),Vector3(45,3.22,0.51),
		Vector3(60,3.15,0.56),Vector3(75,3.06,0.55),Vector3(90,2.98,0.56),Vector3(105,2.88,0.49),
		Vector3(120,2.80,0.49),Vector3(135,2.73,0.46),Vector3(150,2.69,0.44),Vector3(165,2.67,0.42),
		Vector3(180,2.66,0.41)]
	super.wind_turban(outfit)
	source_points = clothes[0]
	triangles = clothes[1]

# This beard is welded to the chest and the shawl, with no crease to follow.
func trim_head(head: Shell) -> void:
	head.split(chest_line,func(_a,_b,_c): return true)
	head.connect_faces()

func below_head(head: Shell, _loop: Dictionary) -> PackedByteArray:
	var marks := PackedByteArray()
	for i in range(0,head.faces.size(),3):
		marks.append(int(chest_line(head.center(i))<0.0))
	return marks

# One flat cap for each loop of open edges along the cut.
func close_beard(head: Shell, marks: PackedByteArray) -> void:
	var next := {}
	var directed := {}
	for i in head.faces.size():
		if marks[i/3]:
			directed[Vector2i(head.faces[i],head.faces[i-2 if i%3==2 else i+1])] = true
	for edge: Vector2i in directed:
		if not directed.has(Vector2i(edge.y,edge.x)) and absf(chest_line(head.points[edge.x]))<0.001 and absf(chest_line(head.points[edge.y]))<0.001:
			next[edge.x] = edge.y
	while not next.is_empty():
		var start: int = next.keys()[0]
		var ring := PackedInt32Array()
		var at := start
		while next.has(at):
			ring.append(at)
			var following: int = next[at]
			next.erase(at)
			at = following
		if ring.size()<3:
			continue
		var middle := Vector3.ZERO
		for i in ring:
			middle += head.points[i]/ring.size()
		head.points.append(middle)
		head.arm.append(0)
		for k in ring.size():
			head.faces.append_array([ring[(k+1)%ring.size()],ring[k],head.points.size()-1])
			marks.append(1)

# Positive on the head. It drops toward the tip and rises over the shawl.
func chest_line(p: Vector3) -> float:
	return p.y-2.42+0.5*maxf(p.z,0.0)-0.25*minf(p.z,0.0)-0.25*maxf(p.x,0.0)

func new_donor() -> RefCounted:
	var donor = load("res://tools/characters/fit.gd").new()
	assert(donor.read_glb(HEAD,{}),"Missing the head donor")
	return donor

func dress(outfit: Outfit) -> void:
	super.dress(outfit)
	outfit.accessories.append(wrap_shawl(outfit.shirt))

# Rest a folded band on the vest, from the right side up to the left shoulder.
func wrap_shawl(shirt: ArrayMesh) -> ArrayMesh:
	var data := shirt.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var vest := PackedVector3Array()
	var used := {}
	for i in range(0,index.size(),3):
		if data[Mesh.ARRAY_COLOR][index[i]].r<0.5:
			for k in 3:
				vest.append(points[index[i+k]])
				used[index[i+k]] = true
	var cloth := TriangleMesh.new()
	cloth.create_from_faces(vest)
	var up := Vector3(-RISE.y,RISE.x,0)
	var radius: Array[PackedFloat32Array] = []
	for i in AROUND:
		var row := PackedFloat32Array()
		for j in ACROSS+1:
			var from := CENTER+up*HALF_WIDTH*(2.0*j/ACROSS-1.0)
			var hit := cloth.intersect_segment(from+heading(i)*0.95,from)
			row.append(0.0 if hit.is_empty() else hit.position.distance_to(from))
		radius.append(row)
	fill_gaps(radius)
	var bare := radius.duplicate(true)
	for step in 5:
		var next := radius.duplicate(true)
		for i in AROUND:
			for j in ACROSS+1:
				var mean := (radius[(i+1)%AROUND][j]+radius[(i+AROUND-1)%AROUND][j]+radius[i][mini(j+1,ACROSS)]+radius[i][maxi(j-1,0)])*0.25
				next[i][j] = maxf(bare[i][j],lerpf(radius[i][j],mean,0.6))
		radius = next
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array[PackedVector3Array] = []
	var binds: Array[Array] = []
	for i in AROUND:
		var row := PackedVector3Array()
		var bind := []
		for j in ACROSS+1:
			var t := 2.0*j/ACROSS-1.0
			# Three soft folds that drift along the band, closed at both edges.
			var fold := 0.5+0.5*cos(t*8.0+0.5*sin(TAU*i/AROUND))
			var lift := (0.022+0.034*fold)*sqrt(maxf(0.0,1.0-pow(t,6)))-0.012*pow(absf(t),12)
			var p := CENTER+up*HALF_WIDTH*t+heading(i)*(radius[i][j]+lift)
			p.x = clampf(p.x,-0.50,SHOULDER)
			row.append(p)
			bind.append(nearest(p,points,used))
		rows.append(row)
		binds.append(bind)
	for i in AROUND:
		var n := (i+1)%AROUND
		for j in ACROSS:
			for c in [[i,j],[n,j],[i,j+1],[i,j+1],[n,j],[n,j+1]]:
				var v: int = binds[c[0]][c[1]]
				st.set_bones(data[Mesh.ARRAY_BONES].slice(v*4,v*4+4))
				st.set_weights(data[Mesh.ARRAY_WEIGHTS].slice(v*4,v*4+4))
				st.add_vertex(rows[c[0]][c[1]])
	st.index()
	st.generate_normals()
	return st.commit()

func heading(i: int) -> Vector3:
	var a := TAU*i/AROUND
	return RISE*cos(a)+Vector3.BACK*sin(a)

# Rays through the armhole find no cloth. Bridge them along the band.
func fill_gaps(radius: Array[PackedFloat32Array]) -> void:
	for j in ACROSS+1:
		var known := []
		for i in AROUND:
			if radius[i][j]>0.12:
				known.append(i)
		assert(known.size()>AROUND/2,"The shawl left the vest")
		for k in known.size():
			var a: int = known[k]
			var b: int = known[(k+1)%known.size()]
			var span := posmod(b-a,AROUND)
			for s in range(1,span):
				radius[(a+s)%AROUND][j] = lerpf(radius[a][j],radius[b][j],float(s)/span)

func nearest(p: Vector3, points: PackedVector3Array, used: Dictionary) -> int:
	var best := -1
	var record := INF
	for i in used:
		var d := p.distance_squared_to(points[i])
		if d<record:
			record = d
			best = i
	return best
