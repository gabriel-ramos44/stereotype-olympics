extends RefCounted
## Shared materials, world-scale mapping and offline 1K texture derivatives.
static var cache := {}
const SHADER = preload("res://scripts/minigames/street/street_ground.gdshader")

static func material(kind: String) -> ShaderMaterial:
	if not cache.has(kind):
		var result := ShaderMaterial.new()
		result.shader = SHADER
		result.set_shader_parameter("albedo_map", load("res://assets/textures/street/" + kind + "_albedo.png"))
		result.set_shader_parameter("tile_metres", 3.0 if kind == "asphalt" else (1.65 if kind == "pavement" else 0.55))
		result.set_shader_parameter("sidewalk", kind == "pavement")
		result.set_shader_parameter("tone", Color("ada798") if kind == "pavement" else (Color("53636d") if kind == "asphalt" else Color("c7a58b")))
		result.set_shader_parameter("paving", kind != "asphalt")
		cache[kind] = result
	return cache[kind]

static func apply_to(body: Node3D, label: String) -> void:
	var kind := ""
	if label == "Road":
		kind = "asphalt"
	elif "Sidewalk" in label or "Median" in label:
		kind = "pavement"
	if not kind.is_empty():
		var mesh: MeshInstance3D = body.get_child(0)
		mesh.material_override = material(kind)
