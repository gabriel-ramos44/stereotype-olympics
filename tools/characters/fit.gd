extends RefCounted
const BASE = preload("res://assets/characters/base15.scn")
const Outfit = preload("res://scripts/characters/base15_appearance.gd")
const Weights = preload("res://tools/base15_weights.gd")
const Mask = preload("res://tools/base15_mask.gd")
const Part = Weights.Part
var body: Array
var weights: Weights
var anatomy: Mask
var source_points: PackedVector3Array
var triangles: PackedInt32Array


func dress(_outfit: Outfit) -> void:
	assert(false, "Missing garment profile")

func after_hair(_outfit: Outfit) -> void:
	pass

func read_glb(path: String, options: Dictionary) -> bool:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path,state)!=OK:
		return false
	var scene := doc.generate_scene(state)
	if not scene:
		return false
	var meshes := scene.find_children("*","MeshInstance3D",true,false)
	if scene is MeshInstance3D:
		meshes.append(scene)
	if meshes.size()!=1 or meshes[0].mesh==null or meshes[0].mesh.get_surface_count()!=1:
		push_error("Expected a single HY3D mesh with one surface. Inspect parts separately.")
		scene.free()
		return false
	var input: MeshInstance3D = meshes[0]
	var data := input.mesh.surface_get_arrays(0)
	var source_bounds := input.mesh.get_aabb()
	var transform := input.transform
	var parent := input.get_parent()
	while parent is Node3D:
		transform = parent.transform*transform
		parent = parent.get_parent()
	var valid: bool = input.mesh.surface_get_primitive_type(0)==Mesh.PRIMITIVE_TRIANGLES
	scene.free()
	if not valid or data[Mesh.ARRAY_INDEX]==null or transform.basis.determinant()<=0:
		return false
	triangles = data[Mesh.ARRAY_INDEX]
	source_points = data[Mesh.ARRAY_VERTEX]
	if source_points.is_empty() or triangles.is_empty() or triangles.size()%3:
		return false
	for index in triangles:
		if index<0 or index>=source_points.size():
			return false
	transform = transform.rotated(Vector3.UP,deg_to_rad(options.get("yaw",0.0)))
	source_points = transform*source_points
	var bounds := source_bounds if transform==Transform3D.IDENTITY else transform*source_bounds
	for point in source_points:
		if not point.is_finite():
			return false

	var height := float(options.get("height",3.8))
	var width := float(options.get("width",1.0))
	var depth := float(options.get("depth",1.0))
	if not bounds.has_volume() or minf(height,minf(width,depth))<=0:
		return false
	var origin := bounds.get_center()
	origin.y = bounds.position.y
	for i in source_points.size():
		source_points[i] = (source_points[i]-origin)*(height/bounds.size.y)*Vector3(width,1,depth)
	print("HY3D ",triangles.size()/3," tris, UV=",data[Mesh.ARRAY_TEX_UV]!=null," normalized XYZ=",bounds.size*(height/bounds.size.y)*Vector3(width,1,depth))
	return true

func bake(hair, paint, tint: Color) -> Outfit:
	var base := BASE.instantiate()
	var donor: MeshInstance3D = base.get_node("Scene/Root/Skeleton3D/Body")
	body = donor.mesh.surface_get_arrays(0)
	anatomy = Mask.new(body,donor.skin)
	weights = Weights.new(body,donor.skin)
	var head := weights.bone_names.find("Head")
	base.free()
	assert(head>=0)
	var outfit := Outfit.new()
	dress(outfit)
	outfit.hair = hair.build(outfit.exposed_body,head,tint)
	after_hair(outfit)
	paint.apply(outfit,body)
	return outfit


