extends RefCounted
## Shared materials, world-scale mapping and offline 1K texture derivatives.
static var cache := {}
const SHADER = preload("res://scripts/minigames/street/street_ground.gdshader")
const Route = preload("res://scripts/minigames/street/street_route.gd")
const TONES := {"asphalt":"424b59", "pavement":"bdab9e", "terracotta":"d2a28a", "curb":"cebca9"}

static func material(kind: String) -> ShaderMaterial:
	if not cache.has(kind):
		var result := ShaderMaterial.new()
		result.shader = SHADER
		var source := "pavement" if kind == "curb" else kind
		result.set_shader_parameter("albedo_map", load("res://assets/textures/street/" + source + "_albedo.png"))
		result.set_shader_parameter("section_length", Route.SECTION_LENGTH)
		result.set_shader_parameter("curb", kind == "curb")
		result.set_shader_parameter("sidewalk", kind == "pavement")
		result.set_shader_parameter("tone", Color(TONES[kind]))
		result.set_shader_parameter("paving", kind != "asphalt")
		cache[kind] = result
	return cache[kind]

static func apply_to(body: Node3D, label: String) -> void:
	var kind := ""
	if label == "Road":
		kind = "asphalt"
	elif label == "CurbLine":
		kind = "curb"
	elif "Sidewalk" in label or "Median" in label:
		kind = "pavement"
	if not kind.is_empty():
		var mesh: MeshInstance3D = body.get_child(0)
		mesh.material_override = material(kind)
		if kind == "curb":
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
