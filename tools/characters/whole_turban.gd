extends "res://tools/characters/whole_vest.gd"
## Waistcoat and tunic whose turban and beard also come from the donor.
## Both follow the head. Only the face, ears and neck are Base15.
const AXIS := Vector3(0,0,-0.02)
## Lower edge of the turban on the donor, as [signed angle, height, radius].
var brim: Array[Vector3] = [Vector3(-180,2.67,0.34),Vector3(-165,2.67,0.36),Vector3(-150,2.69,0.39),
	Vector3(-135,2.73,0.42),Vector3(-120,2.79,0.47),Vector3(-105,2.88,0.50),Vector3(-90,2.98,0.56),
	Vector3(-75,3.06,0.56),Vector3(-60,3.15,0.54),Vector3(-45,3.21,0.50),Vector3(-30,3.27,0.49),
	Vector3(-15,3.31,0.49),Vector3(0,3.31,0.48),Vector3(15,3.29,0.48),Vector3(30,3.27,0.49),
	Vector3(45,3.23,0.49),Vector3(60,3.16,0.54),Vector3(75,3.06,0.56),Vector3(90,2.98,0.56),
	Vector3(105,2.88,0.50),Vector3(120,2.80,0.47),Vector3(135,2.74,0.42),Vector3(150,2.70,0.39),
	Vector3(165,2.67,0.36),Vector3(180,2.67,0.34)]
## Edge between the vest and the sleeve, as [height, distance from the middle, unused].
var armhole: Array[Vector3] = [Vector3(1.80,0.446,0),Vector3(1.90,0.430,0),Vector3(2.05,0.410,0),
	Vector3(2.15,0.420,0),Vector3(2.25,0.441,0),Vector3(2.33,0.464,0)]
## Top of the beard on the Base15 face, as [angle, height, unused].
var whiskers: Array[Vector3] = [Vector3(0,2.735,0),Vector3(20,2.745,0),Vector3(34,2.80,0),
	Vector3(46,2.91,0),Vector3(54,3.10,0),Vector3(60,3.45,0),Vector3(180,3.45,0)]
## The donor chin sits lower than its ears when both meet the Base15 head.
var chin_lift := 0.06
var chin_back := 0.05
var turban_lift := 0.20
var beard: ArrayMesh

func _init() -> void:
	forward = 0.09
	thigh_top = 0.0
	arm_top = 1.79
	waist_cut = 0.965
	shoe_cut = 0.25
	crease = [Vector3(0,2.430,0.231),Vector3(15,2.430,0.234),Vector3(30,2.430,0.244),Vector3(45,2.450,0.233),
		Vector3(60,2.475,0.224),Vector3(75,2.478,0.215),Vector3(90,2.490,0.203),Vector3(105,2.492,0.184),
		Vector3(120,2.490,0.173),Vector3(135,2.478,0.166),Vector3(150,2.480,0.156),Vector3(180,2.475,0.147)]
	collar_front = Vector3(0,2.430,0.171)
	collar_back = Vector3(0,2.475,-0.207)

func cuff_line(p: Vector3) -> float:
	return p.y-1.504-0.485*(absf(p.x)-0.80)-0.61*(p.z-0.14)

func armhole_line(p: Vector3) -> float:
	return absf(p.x)-Shell.sample(armhole,p.y).y

# Just under the tunic, which hangs lower at the front.
func hem_line(p: Vector3) -> float:
	return p.y-waist_cut-0.028*(1.0-smoothstep(0.0,0.42,p.z))

func ankle_line(p: Vector3) -> float:
	return p.y-shoe_cut-0.028*smoothstep(0.02,0.20,p.z)

# Keep the front of the neck behind the open collar.
func tuck_neck() -> void:
	super.tuck_neck()
	var vertices: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var p := vertices[i]
		if p.z>0.0 and p.y>2.10 and absf(p.x)<0.3:
			p.z *= lerpf(0.70,1.0,smoothstep(2.44,2.54,p.y))
			vertices[i] = p
	body[Mesh.ARRAY_VERTEX] = vertices

func cut_layers() -> void:
	shell.split(hem_line,shell.off_arm)
	shell.split(ankle_line,shell.off_arm)

func part_of(center: Vector3, on_arm: bool) -> int:
	if on_arm:
		return super.part_of(center,on_arm)
	if hem_line(center)<0.0:
		return Piece.PANTS if ankle_line(center)>0.0 else Piece.SHOES
	return SLEEVES if beside_arm(center,on_arm) and armhole_line(center)>0.0 else Piece.SHIRT

# The scanned neck is slimmer than the Base15 nape it has to cover.
func settle(p: Vector3, on_arm: bool) -> Vector3:
	var nape := smoothstep(2.05,2.42,p.y)*(1.0-smoothstep(0.02,0.14,p.z))*(1.0-smoothstep(0.24,0.40,absf(p.x)))
	var q := super.settle(p,on_arm)
	q.z -= 0.045*nape
	return q

func spread(p: Vector3, on_arm: bool) -> float:
	return 0.6*(smoothstep(1.60,1.74,p.y) if on_arm else smoothstep(1.40,1.52,p.y))

func wind_turban(outfit: Outfit) -> void:
	var points := source_points.duplicate()
	for i in points.size():
		points[i].z -= forward
	# Skip the arm selection, which only matters for the clothes.
	var head := Shell.new(points,triangles,9.0,0.0)
	trim_head(head)
	var loop := head.seam(brim_line,on_brim(0.0),on_brim(180.0))
	var wrap := head.flood(loop,func(p): return p.y>3.65)
	var clothes := below_head(head,loop)
	var hidden := PackedByteArray()
	for i in wrap.size():
		assert(not (wrap[i] and clothes[i]),"The turban seam leaked into the clothes")
		hidden.append(int(not wrap[i] and not clothes[i]))
	outfit.accessories.append(rigid(head,wrap,place_turban))
	close_beard(head,hidden)
	beard = rigid(head,hidden,func(p): return p)

# Cuts needed before the seams are traced.
func trim_head(_head: Shell) -> void:
	pass

func below_head(head: Shell, loop: Dictionary) -> PackedByteArray:
	loop.merge(head.seam(collar_line,collar_front,collar_back))
	return head.flood(loop,func(p): return p.y<1.6)

# Fill the openings left by the cut under the beard.
func close_beard(_head: Shell, _marks: PackedByteArray) -> void:
	pass

func on_brim(angle: float) -> Vector3:
	var edge := Shell.sample(brim,angle)
	return Vector3(edge.z*sin(deg_to_rad(angle)),edge.y,edge.z*cos(deg_to_rad(angle))-forward)

func brim_line(p: Vector3) -> float:
	return p.y-Shell.sample(brim,rad_to_deg(atan2(p.x,p.z+forward))).y

# The donor head is shorter than the Base15 skull.
func place_turban(p: Vector3) -> Vector3:
	return Vector3(p.x*1.045,p.y+turban_lift,(p.z+forward-0.035)*1.05)

func head_bone() -> int:
	return weights.bone_names.find("Head")

# One welded piece that turns with the head.
func rigid(head: Shell, marks: PackedByteArray, place: Callable) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_bones(PackedInt32Array([head_bone(),0,0,0]))
	st.set_weights(PackedFloat32Array([1,0,0,0]))
	for i in head.faces.size():
		if marks[i/3]:
			st.add_vertex(place.call(head.points[head.faces[i]]))
	st.index()
	st.generate_normals()
	return st.commit()

func after_hair(outfit: Outfit) -> void:
	outfit.hair = join_hair(outfit.hair,fit_beard(outfit.exposed_body.generate_triangle_mesh()))
	super.after_hair(outfit)

# Lay the donor beard, sideburns and nape over the Base15 skull. Cut the outline
# first, then rest that edge on the skin.
func fit_beard(skull: TriangleMesh) -> ArrayMesh:
	var data := beard.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i] = place_beard(points[i])
	var hair := Shell.new(points,data[Mesh.ARRAY_INDEX],9.0,0.0)
	hair.split(outline_depth,func(_a,_b,_c): return true)
	hair.keep(func(p,_on_arm): return outline_depth(p)>0.0)
	hair.connect_faces()
	for i in hair.points.size():
		var p := hair.points[i]
		var flat := Vector3(p.x,0,p.z)-AXIS
		var ray := flat.normalized()
		var from := AXIS+Vector3.UP*p.y
		var hit := skull.intersect_segment(from+ray*0.9,from)
		if hit.is_empty():
			# A ray along an edge of the skull can slip through.
			hit = skull.intersect_segment(from+ray*0.9+Vector3(0.002,0.001,0.001),from)
		var radius := flat.length()
		if not hit.is_empty() and p.y>2.58:
			var bare: float = (hit.position-from).length()
			radius = lerpf(bare+0.007,maxf(radius,bare+0.022),smoothstep(0.0,0.05,outline_depth(p)))
		hair.points[i] = from+ray*radius
	# The underside returns to the neck, where nothing shows.
	hair.keep(func(p,_on_arm): return Vector2(p.x,p.z).length()>0.235)
	var marks := PackedByteArray()
	marks.resize(hair.faces.size()/3)
	marks.fill(1)
	return rigid(hair,marks,func(p): return p)

func place_beard(p: Vector3) -> Vector3:
	var edge := Shell.sample(brim,rad_to_deg(atan2(p.x,p.z+forward))).y
	p.z += forward-0.035
	var angle := absf(rad_to_deg(atan2(p.x,p.z)))
	var side := smoothstep(28.0,75.0,angle)
	# Reach under the turban, which sits higher on this skull.
	var tuck := 0.09*smoothstep(edge-0.16,edge,p.y)*smoothstep(75.0,110.0,angle)
	p.y += lerpf(chin_lift,0.20,side*smoothstep(2.45,2.85,p.y))+tuck
	p.x *= 1.07
	p.z -= chin_back*(1.0-side)
	return p
# Distance to the outline over the face, positive on the hair.
func outline_depth(p: Vector3) -> float:
	var angle := absf(rad_to_deg(atan2(p.x,p.z)))
	var at := Vector2(deg_to_rad(angle)*0.5,p.y)
	var depth := INF
	for i in range(1,whiskers.size()):
		var a := Vector2(deg_to_rad(whiskers[i-1].x)*0.5,whiskers[i-1].y)
		var b := Vector2(deg_to_rad(whiskers[i].x)*0.5,whiskers[i].y)
		depth = minf(depth,at.distance_to(Geometry2D.get_closest_point_to_segment(at,a,b)))
	if p.y>Shell.sample(whiskers,angle).y:
		depth = -depth
	if angle<60.0:
		return depth
	var ear := Vector2((p.z+0.055)/0.125,(p.y-3.055)/0.185).length()
	return minf(depth,(ear-1.0)*0.13)
static func join_hair(a: ArrayMesh, b: ArrayMesh) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(a,0,Transform3D.IDENTITY)
	st.append_from(b,0,Transform3D.IDENTITY)
	return st.commit()
