extends Node3D
## Brief world-space camera flash, independent of the phone lowering animation.
const DURATION := 0.12
static var mesh: SphereMesh
static var material: StandardMaterial3D
var remaining := 0.0
var glow: MeshInstance3D
var light: OmniLight3D

func _ready() -> void:
	if mesh == null:
		mesh = SphereMesh.new()
		mesh.radius = 0.045
		mesh.height = 0.09
		mesh.radial_segments = 12
		mesh.rings = 6
		material = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(0.86, 0.95, 1.0)
	glow = MeshInstance3D.new()
	glow.mesh = mesh
	glow.material_override = material
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)
	light = OmniLight3D.new()
	light.light_color = Color(0.88, 0.95, 1.0)
	light.omni_range = 1.4
	light.shadow_enabled = false
	add_child(light)
	hide()
	set_process(false)

func fire(origin: Vector3) -> void:
	global_position = origin
	remaining = DURATION
	glow.scale = Vector3.ONE
	glow.transparency = 0.0
	light.light_energy = 3.0
	show()
	set_process(true)

func _process(delta: float) -> void:
	remaining = maxf(0.0, remaining - delta)
	var strength := remaining / DURATION
	glow.transparency = 1.0 - strength
	glow.scale = Vector3.ONE * (0.6 + strength * 0.4)
	light.light_energy = 3.0 * strength * strength
	if remaining == 0.0:
		hide()
		set_process(false)
