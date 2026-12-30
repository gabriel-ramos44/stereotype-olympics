extends RefCounted
## Authoring only. Batch the piles, bindings and crossbars of each pier.
var materials := {}
var trim_meshes := {}
var wood := StandardMaterial3D.new()
var piling := ShaderMaterial.new()
var post := CylinderMesh.new()
var beam := BoxMesh.new()

func _init() -> void:
	piling.shader = preload("res://scenes/minigames/kangaroo/maps/coast/piling.gdshader")
	wood.vertex_color_use_as_albedo = true
	wood.vertex_color_is_srgb = true
	wood.roughness = .85
	post.radial_segments = 12
	post.height = 1.
	post.top_radius = .5
	post.bottom_radius = .5

func deck_material(coral: bool, ramp: bool, half_width := 0., half_height := 0.) -> ShaderMaterial:
	var key := Vector4(float(coral),float(ramp),half_width,half_height)
	if not materials.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scenes/minigames/kangaroo/maps/coast/pier.gdshader")
		mat.set_shader_parameter("paint",Color("ef6846") if coral else Color("149c98"))
		mat.set_shader_parameter("slope",.25 if ramp else 0.)
		mat.set_shader_parameter("half_width",half_width)
		mat.set_shader_parameter("half_height",half_height)
		materials[key] = mat
	return materials[key]

func part(st: SurfaceTool, mesh: Mesh, pos: Vector3, size: Vector3, tint: Color, basis := Basis.IDENTITY) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	st.set_color(tint)
	var normals_basis := basis.inverse().transposed()
	for i in arrays[Mesh.ARRAY_INDEX]:
		st.set_normal((normals_basis*(normals[i]/size)).normalized())
		st.add_vertex(pos+basis*(vertices[i]*size))

func instance(label: String, mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = piling if label=="Pier" else wood
	return node

func trim(points: PackedVector2Array, kind: String, stretch: Vector2) -> MeshInstance3D:
	var key := kind+str(stretch)
	if not trim_meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		# A continuous profile with mitred corners, including the inside of the fork.
		var slope := .25 if kind=="ramp" else 0.
		var offsets := PackedVector2Array()
		for i in points.size():
			var back := ((points[i]-points[i-1])*stretch).normalized()
			var next := ((points[(i+1)%points.size()]-points[i])*stretch).normalized()
			offsets.append(Vector2(-back.y-next.y,back.x+next.x)/(1.+back.dot(next)))
		var profile := [Vector2(.134,0),Vector2(.114,.023),Vector2(.005,.023),Vector2(-.029,-.013),Vector2(-.029,-.081),Vector2(.002,-.105)]
		var bolt := CylinderMesh.new()
		bolt.radial_segments = 6
		bolt.height = 1.
		bolt.top_radius = .5
		bolt.bottom_radius = .5
		for i in points.size():
			var a := points[i-1]*stretch
			var b := points[i]*stretch
			if kind=="fork":
				a.y -= 1.3*stretch.y
				b.y -= 1.3*stretch.y
			var edge := b-a
			var outward := Vector3(edge.y,0,-edge.x).normalized()
			for j in range(1,profile.size()):
				var corners := PackedVector3Array()
				for k in [j-1,j]:
					for end in [i-1,i]:
						var v: Vector2 = (a if end==i-1 else b)+offsets[end]*profile[k].x
						corners.append(Vector3(v.x,profile[k].y-v.y*slope,v.y))
				var normal := (corners[1]-corners[0]).cross(corners[2]-corners[0]).normalized()
				st.set_color(Color("ffe7b8") if j<5 else Color("aa8254"))
				st.set_normal(normal)
				for n in [0,2,1,2,3,1]: st.add_vertex(corners[n])
			var count := maxi(1,roundi(edge.length()/1.27))
			for j in count:
				var v := a.lerp(b,(j+.5)/count)
				var center := Vector3(v.x,-.255-v.y*slope,v.y)
				var axes := Basis(Quaternion(Vector3.UP,outward))
				part(st,bolt,center,Vector3(.102,.023,.102),Color("433b31"),axes)
				part(st,bolt,center+outward*.015,Vector3(.068,.026,.068),Color("d5b57c"),axes)
		st.index()
		trim_meshes[key] = st.commit()
	return instance("PaintedEdge",trim_meshes[key])

func anchors(kind: String, half: float) -> Array:
	match kind:
		"square": return [Vector2(-1,-1)*half,Vector2(1,-1)*half,Vector2(1,1)*half,Vector2(-1,1)*half]
		"beam": return [Vector2(0,-2),Vector2(0,2)]
		"triangle": return [Vector2(0,-1.35),Vector2(-1.15,1),Vector2(1.15,1)]
		"T": return [Vector2(-1.8,-1),Vector2(1.8,-1),Vector2(0,1.85)]
		"L": return [Vector2(0,-1.4),Vector2(0,1.3),Vector2(2.35,1.3)]
		"fork": return [Vector2(-1.55,-2.6),Vector2(-1.55,0),Vector2(1.55,0),Vector2(1.55,-2.6)]
		"cross","diamond": return [Vector2(-1.16,0),Vector2(0,-1.45),Vector2(1.16,0),Vector2(0,1.45)]
		"ramp": return anchors("square",.98)
	return anchors("square",.75)

func supports(kind: String, elevation: float, stretch: Vector2, half := 0.) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var positions := anchors(kind,half-.56)
	var diameter := .72 if half>0 else (.57 if elevation>3. else .505)*stretch.x
	var base := -11.-elevation
	for i in positions.size():
		var p: Vector2 = positions[i]*stretch
		var top := -.36-(p.y*.25 if kind=="ramp" else 0.)
		var center := Vector3(p.x,(top+base)*.5,p.y)
		part(st,post,center,Vector3(diameter,top-base,diameter),Color("895637") if i%2 else Color("a16a41"))
		var waterline := -9.6-elevation
		part(st,post,Vector3(p.x,waterline-.35,p.y),Vector3(diameter+.05,1.6,diameter+.05),Color("594330"))
		var seat := top-.24 if half==0. else (-1.12 if half>5. else -1.32)
		var span := diameter*1.36
		part(st,beam,Vector3(p.x,seat,p.y),Vector3(span,.29,span),Color("95552f"))
		part(st,post,Vector3(p.x,seat-.19,p.y),Vector3(diameter+.09,.13,diameter+.09),Color("414348"))
		for level in [.33,.436,.542]:
			part(st,post,Vector3(p.x,seat-level,p.y),Vector3(diameter+.065,.095,diameter+.065),Color("e0ae6b"))
		if i>0 or (i==0 and kind=="square"):
			var other: Vector2 = positions[i-1]*stretch
			var run := Vector3(p.x-other.x,0,p.y-other.y)
			var height := seat-.25*(other.y-p.y)*.5 if kind=="ramp" else seat
			var joist := Vector3(run.x,-.25*run.z if kind=="ramp" else 0.,run.z)
			var bridge := Vector3((p.x+other.x)*.5,height,(p.y+other.y)*.5)
			part(st,beam,bridge,Vector3(.24,.24,joist.length()),Color("704229"),Basis(Quaternion(Vector3.BACK,joist.normalized())))
			# Knee braces meet each post below its bindings.
			if run.length()>1.35:
				var brace_length := minf(run.length()*.37,1.15)
				for side in [-1,1]:
					var end: Vector3 = bridge+joist*.5*side
					var foot := end-Vector3.UP*1.26
					var head: Vector3 = end-joist.normalized()*brace_length*side
					var rise := head-foot
					part(st,beam,(foot+head)*.5,Vector3(.17,rise.length(),.19),Color("965e39"),Basis(Quaternion(Vector3.UP,rise.normalized())))
		if (elevation>3. or half>0.) and i>0:
			var q: Vector2 = positions[i-1]*stretch
			var axis := Vector3(p.x-q.x,2.7,p.y-q.y)
			var mid := Vector3((p.x+q.x)*.5,-2.55,(p.y+q.y)*.5)
			part(st,beam,mid,Vector3(.245,axis.length(),.26),Color("79472f"),Basis(Quaternion(Vector3.UP,axis.normalized())))
	st.index()
	return instance("Pier",st.commit())

func starting_rail() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coil := TorusMesh.new()
	coil.inner_radius = .204
	coil.outer_radius = .285
	coil.rings = 20
	coil.ring_segments = 6
	var rope := CylinderMesh.new()
	rope.radial_segments = 7
	rope.cap_top = false
	rope.cap_bottom = false
	rope.height = 1.
	var hemp := Color("e6b574")
	for side in [-1,1]:
		var previous := Vector3.ZERO
		for point in [Vector2(4.55,-5.8),Vector2(5.82,-2.4),Vector2(5.82,1.6),Vector2(5.82,5.7)]:
			var foot := Vector3(side*point.x,0,point.y)
			part(st,post,foot+Vector3.UP*.43,Vector3(.426,1.52,.426),Color("8b5535"))
			part(st,post,foot+Vector3.UP*1.194,Vector3(.39,.015,.39),Color("c58a50"))
			part(st,post,foot+Vector3.UP*.085,Vector3(.462,.17,.462),Color("493539"))
			for j in 3:
				part(st,coil,foot+Vector3.UP*(.87+j*.078),Vector3.ONE,hemp,Basis(Vector3.RIGHT,.052*side))
			var knot := foot+Vector3.UP*.95
			if previous != Vector3.ZERO:
				var a := previous
				for j in range(1,17):
					var b := rope_point(previous,knot,j/16.)
					var delta := b-a
					part(st,rope,(a+b)*.5,Vector3(.06,delta.length()+.008,.06),hemp,Basis(Quaternion(Vector3.UP,delta.normalized())))
					a = b
				for j in 5:
					var t := .14+j*.18
					var left := rope_point(previous,knot,t-.072)
					var right := rope_point(previous,knot,t+.072)
					var tip := (left+right)*.5+Vector3(side*.15,-.59,.065)
					var fold := (left+right)*.5+Vector3(-side*.038,-.015,0)
					var tint: Color = [Color("fa503b"),Color("11b5ae"),Color("ffc535")][j%3]
					flag_face(st,left,fold,tip,tint)
					flag_face(st,fold,right,tip,tint)
			previous = knot
	st.index()
	return instance("StartingRail",st.commit())

func rope_point(a: Vector3,b: Vector3,t: float) -> Vector3:
	return a.lerp(b,t)-Vector3.UP*(.84*t*(1.-t))

func flag_face(st: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,tint: Color) -> void:
	var normal := (c-a).cross(b-a).normalized()
	st.set_color(tint)
	st.set_normal(normal)
	for p in [a,b,c]: st.add_vertex(p)
	st.set_normal(-normal)
	for p in [a,c,b]: st.add_vertex(p)
