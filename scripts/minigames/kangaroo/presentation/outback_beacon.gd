extends Node3D
## The open light column shares its footprint with the ground ring.
const RADIUS := 2.0
var beam := MeshInstance3D.new()
var ring := MeshInstance3D.new()
var light := ShaderMaterial.new()
var rim := StandardMaterial3D.new()

func _ready() -> void:
	var column := CylinderMesh.new()
	column.top_radius = RADIUS
	column.bottom_radius = RADIUS
	column.height = 9.
	column.cap_top = false
	column.cap_bottom = false
	column.radial_segments = 64
	beam.mesh = column
	beam.position.y = column.height*.5
	light.shader = preload("res://assets/kangaroo/waypoint.gdshader")
	beam.material_override = light
	var hoop := TorusMesh.new()
	hoop.inner_radius = RADIUS-.06
	hoop.outer_radius = RADIUS+.06
	ring.mesh = hoop
	ring.scale.y = .25
	ring.position.y = .025
	rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rim
	for item in [beam,ring]:
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(item)

func mark(point: Vector3, tint: Color) -> void:
	global_position = point
	rim.albedo_color = tint
	light.set_shader_parameter("tint",tint)
