extends CharacterBody3D

signal jumped
signal landed
signal presentation_reset

const Settings = preload("res://scripts/minigames/kangaroo/bhop_settings.gd")
@export var settings: Resource = Settings.new()
var is_player := false
var team_id := 0
var move_input := Vector2.ZERO # X right, Y forward.
var view_yaw := 0.0
var jump_held := false
var active := true
var visual: Node3D
var jumped_last_tick := false
var reset_pending := false

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 # Test riders do not obstruct each other.
	floor_snap_length = 0.0
	floor_stop_on_slope = false
	floor_constant_speed = false
	floor_max_angle = deg_to_rad(45.0)
	safe_margin = 0.0005
	var collision := CollisionShape3D.new()
	# Source standing hull: 32 x 32 x 72 units. Visual mount never changes physics.
	var shape := BoxShape3D.new()
	shape.size = Vector3(32, 72, 32) * Settings.METERS_PER_UNIT
	collision.shape = shape
	collision.position.y = shape.size.y * 0.5
	add_child(collision)

func _physics_process(delta: float) -> void:
	if not active:
		return
	var grounded := is_on_floor() and not reset_pending
	reset_pending = false
	jumped_last_tick = grounded and jump_held
	var horizontal := Vector3(velocity.x, 0, velocity.z)
	var command := move_input.limit_length()
	var wish := Basis(Vector3.UP, view_yaw) * Vector3(command.x, 0, -command.y)
	# Jump before friction, including the first tick after landing. No speed clamp.
	if jumped_last_tick:
		horizontal = settings.begin_jump(horizontal, wish.normalized(), command.length())
		velocity.y = settings.jump_speed * Settings.METERS_PER_UNIT
		grounded = false
		jumped.emit()
	elif grounded:
		horizontal = settings.apply_friction(horizontal, delta)
		velocity.y = 0.0
	if wish.length_squared() > 0.0:
		horizontal = settings.accelerate(horizontal, wish.normalized(), settings.max_speed * Settings.METERS_PER_UNIT * command.length(), not grounded, delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	var half_gravity: float = settings.gravity * Settings.METERS_PER_UNIT * delta * 0.5
	if not grounded:
		velocity.y = maxf(velocity.y - half_gravity, -settings.max_fall_speed * Settings.METERS_PER_UNIT)
	var was_grounded := is_on_floor()
	move_and_slide()
	if is_on_floor():
		velocity.y = 0.0
		if not was_grounded:
			landed.emit()
	else:
		velocity.y = maxf(velocity.y - half_gravity, -settings.max_fall_speed * Settings.METERS_PER_UNIT)
	if is_instance_valid(visual):
		visual.rotation.y = view_yaw

func reset_at(origin: Vector3) -> void:
	global_position = origin
	velocity = Vector3.ZERO
	move_input = Vector2.ZERO
	jump_held = false
	jumped_last_tick = false
	reset_pending = true
	presentation_reset.emit()
