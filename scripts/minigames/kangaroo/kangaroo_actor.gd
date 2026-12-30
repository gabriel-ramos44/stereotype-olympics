extends CharacterBody3D

signal jumped
signal landed
signal presentation_reset

const Settings = preload("res://scripts/minigames/kangaroo/kangaroo_movement.gd")
@export var settings: Resource = Settings.new()
var is_player := false
var team_id := 0
var move_input := Vector2.ZERO # X right, Y forward.
var view_yaw := 0.0
var jump_held := false
var active := true
var network_replica := false
var replicated_grounded := false
var visual: Node3D
var jumped_last_tick := false
var reset_pending := false
var boosts: Node3D
var race_slot := 0
var seeking_boost := false
var mounted_contact: CharacterBody3D

func _ready() -> void:
	set_notify_transform(true)
	collision_layer = 0
	collision_mask = 1
	floor_snap_length = 0.0
	floor_stop_on_slope = false
	floor_constant_speed = false
	floor_max_angle = deg_to_rad(45.0)
	safe_margin = 0.0005
	var support := CollisionShape3D.new()
	var support_shape := BoxShape3D.new()
	support_shape.size = Vector3(32,72,32)*Settings.METERS_PER_UNIT
	support.shape = support_shape
	support.position.y = support_shape.size.y*.5
	add_child(support)
	mounted_contact = CharacterBody3D.new()
	mounted_contact.name = "MountedContact"
	mounted_contact.top_level = true
	mounted_contact.collision_layer = 2
	mounted_contact.collision_mask = 2
	mounted_contact.safe_margin = .0005
	mounted_contact.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_child(mounted_contact)
	mounted_contact.global_position = global_position
	# Arcade contact around the main mounted mass. Limbs and tail stay permissive.
	add_capsule("MountedBody",Vector3(0,.95,-.18),.38,1.90)

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and is_instance_valid(mounted_contact):
		mounted_contact.global_position = global_position

func sync_mounted_contact() -> void:
	mounted_contact.global_position = global_position
	mounted_contact.global_rotation.y = view_yaw
	mounted_contact.force_update_transform()

func add_capsule(label: String, center: Vector3, radius: float, height: float, pitch := 0.0) -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	var collision := CollisionShape3D.new()
	collision.name = label
	collision.shape = shape
	collision.position = center
	collision.rotation.x = pitch
	mounted_contact.add_child(collision)

func presentation_grounded() -> bool:
	return replicated_grounded if network_replica else is_on_floor()

func _physics_process(delta: float) -> void:
	if not active:
		return
	sync_mounted_contact()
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
		seeking_boost = boosts != null and boosts.race.returning(race_slot)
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
	mounted_contact.velocity = velocity
	mounted_contact.move_and_slide()
	# Use the resolved travel, including the part before first contact and each slide.
	velocity = (mounted_contact.global_position-global_position)/delta
	var start := global_position
	move_and_slide()
	if seeking_boost:
		if is_on_floor():
			seeking_boost = false
		else:
			var lift: float = boosts.crossing(start,global_position)
			if lift>0.:
				velocity.y += lift
				seeking_boost = false
	mounted_contact.global_position = global_position
	mounted_contact.force_update_transform()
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
	seeking_boost = false
	reset_pending = true
	if is_instance_valid(mounted_contact):
		mounted_contact.global_position = origin
		mounted_contact.global_rotation.y = view_yaw
		mounted_contact.force_update_transform()
	presentation_reset.emit()
