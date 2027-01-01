extends Node3D
## Loading platform hanging from the crane. The hook lets go while everyone loads, so it never hides the floor.
const Kit = preload("res://scripts/prototypes/factory/kit.gd")
const HOOK_TIME := 0.9
## Seconds before the lift when the hook comes back.
const RETURN := 1.6
const RISE := 13.0
var hook: MeshInstance3D
var away := 0.0

func _ready() -> void:
	add_child(Kit.piece("deck"))
	hook = Kit.piece("hook")
	hook.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hook)
	var rope := CylinderMesh.new()
	rope.top_radius = 0.035
	rope.bottom_radius = 0.035
	rope.height = 14.0
	rope.radial_segments = 6
	rope.rings = 0
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("2b3a56")
	for x in [-0.1, 0.1]:
		var cable := MeshInstance3D.new()
		cable.mesh = rope
		cable.position = Vector3(x, 9.9, 0)
		cable.material_override = steel
		cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hook.add_child(cable)

func present(delta: float, height: float, resting: bool, left: float) -> void:
	position.y = height
	visible = height < 16.0
	var released := resting and left > RETURN
	away = move_toward(away, 1.0 if released else 0.0, delta / HOOK_TIME)
	hook.position.y = RISE * away * away
	hook.visible = away < 1.0
