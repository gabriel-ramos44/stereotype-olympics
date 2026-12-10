extends Node3D
## PYROLUX smoke shader, adapted to a short horizontal aerosol and face cloud.
## Original pack and its MIT license remain intact under assets/.

const SmokeShader = preload("res://assets/free-smoke-vfx-godot-4_v1.0.2/project/addons/pyrolux_fx/shaders/pyrolux_puff.gdshader")
const SmokeMeshes = preload("res://assets/free-smoke-vfx-godot-4_v1.0.2/project/addons/pyrolux_fx/core/pyrolux_meshes.gd")
const STREAM_PUFFS := 160
const FACE_PUFFS := 64
const TRAVEL_TIME := 0.14
const FACE_LIFETIME := 0.26
const TAIL_TIME := TRAVEL_TIME + FACE_LIFETIME * 1.15
var stream: MeshInstance3D
var face_mist: MeshInstance3D
var stream_material: ShaderMaterial
var face_material: ShaderMaterial
var source_position := Vector3.ZERO
var face_position := Vector3.ZERO
var age := 0.0

func _ready() -> void:
	stream_material = make_material(false)
	face_material = make_material(true)
	stream = make_layer(STREAM_PUFFS, stream_material)
	face_mist = make_layer(FACE_PUFFS, face_material)

func make_material(impact: bool) -> ShaderMaterial:
	var result := ShaderMaterial.new()
	result.shader = SmokeShader
	var parameters := {
		"seed": 5197 if impact else 2731,
		"kind": 1, "mode": 1, "level": 1.0,
		"shape": 5 if impact else 1,
		"shape_size": Vector3.ONE * (0.035 if impact else 0.008),
		"spawn_offset": Vector3.ZERO,
		"delay": TRAVEL_TIME if impact else 0.0,
		"lifetime": FACE_LIFETIME if impact else TRAVEL_TIME,
		"lifetime_var": 0.15 if impact else 0.08,
		"velocity": Vector3(0, 0.10, 0) if impact else Vector3.ZERO,
		"spread": 0.8 if impact else 0.045,
		"speed_var": 0.10 if impact else 0.025,
		"drag": 0.0, "buoyancy": 0.0, "gravity": 0.0,
		"wind_follow": 0.0, "wind": Vector3.ZERO,
		"turbulence": 0.12 if impact else 0.06,
		"turb_freq": 2.0,
		"size_start": 0.12 if impact else 0.025,
		"size_end": 0.34 if impact else 0.16,
		"size_curve": 0.7, "size_var": 0.30,
		"smoke_opacity": 0.60 if impact else 0.35,
		"fade_in": 0.12, "fade_out": 0.50,
		"erosion": 0.45, "noise_scale": 1.2, "noise_speed": 0.35,
		"octaves": 2, "softness": 0.65,
		"glow_under": 0.0, "smoke_light": 0.30,
		"spin": 0.6, "inherit": 0.0,
		"near_fade": 0.01, "soft_distance": 0.06,
		"col_smoke": Color(0.98, 0.60, 0.23, 0.85),
		"emission": 0.0, "intensity": 0.0,
	}
	for key: String in parameters:
		result.set_shader_parameter(key, parameters[key])
	return result

func make_layer(count: int, material: ShaderMaterial) -> MeshInstance3D:
	var layer := MeshInstance3D.new()
	layer.mesh = SmokeMeshes.quads(count)
	layer.material_override = material
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(layer)
	layer.top_level = true
	layer.global_transform = Transform3D.IDENTITY
	return layer

func update_stream(origin: Vector3, face: Vector3, elapsed: float, duration: float) -> void:
	source_position = origin
	face_position = face
	age = elapsed
	var delta := face - origin
	if delta.length_squared() < 0.0001:
		hide()
		return
	show()
	var direction := delta.normalized()
	var right := Vector3.UP.cross(direction).normalized()
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	var forward := right.cross(direction).normalized()
	stream_material.set_shader_parameter("em_origin", origin)
	stream_material.set_shader_parameter("em_x", right)
	stream_material.set_shader_parameter("em_y", direction)
	stream_material.set_shader_parameter("em_z", forward)
	stream_material.set_shader_parameter("velocity", Vector3(0, delta.length() / TRAVEL_TIME, 0))
	face_material.set_shader_parameter("em_origin", face)
	var lower := Vector3(minf(origin.x, face.x), minf(origin.y, face.y), minf(origin.z, face.z)) - Vector3.ONE * 0.7
	var bounds := AABB(lower, delta.abs() + Vector3.ONE * 1.4)
	for layer in [stream, face_mist]:
		layer.custom_aabb = bounds
		var material: ShaderMaterial = layer.material_override
		material.set_shader_parameter("time", elapsed)
		material.set_shader_parameter("age", elapsed)
		material.set_shader_parameter("spawn_window", duration)
