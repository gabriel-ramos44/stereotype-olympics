extends "res://scripts/minigames/kangaroo/bhop_sandbox.gd"
## Ocean-only view switch. The eye follows the physical hull, not visual bounce.
var first_person := false
@export var use_source_movement := false

func _ready() -> void:
	movement_settings = preload("res://scripts/minigames/kangaroo/bhop_settings.gd").new() if use_source_movement else preload("res://scripts/minigames/kangaroo/arcade_settings.gd").new()
	super._ready()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_V:
		first_person = not first_person
		if is_instance_valid(player.visual):
			player.visual.visible = not first_person
		get_viewport().set_input_as_handled()
		return
	super._unhandled_input(event)

func _process(delta: float) -> void:
	if not first_person:
		super._process(delta)
		return
	camera.global_position = player.global_position + Vector3.UP * 1.65
	camera.rotation = Vector3(pitch, yaw, 0)
	camera.near = 0.05
