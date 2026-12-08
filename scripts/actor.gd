extends CharacterBody3D

const Appearance = preload("res://scripts/characters/character_appearance.gd")

const MODEL = preload("res://assets/reanimated-char/character-medium.glb")
const MODEL_SCALE := 0.48
const THROW_GRAVITY := preload("res://scripts/projectile.gd").GRAVITY
var arena: Node3D
var is_player := false
var team_id := 0
const MAX_HEALTH := 3
var health := MAX_HEALTH
const MAX_AMMO := 5
const EMERGENCY_DELAY := 5.0
var ammo := 4:
	set(value):
		var next := clampi(value, 0, MAX_AMMO)
		if next != ammo:
			ammo = next
			ammo_changed.emit(ammo)
var empty_time := 0.0
signal health_changed(value: int)
signal ammo_changed(value: int)
signal hit_received(head_hit: bool)
signal defeated
signal throw_released(origin: Vector3, initial: Vector3)
signal throw_blocked(point: Vector3)
var ai_controller = preload("res://scripts/opponent_controller.gd").new()
var hand_bone := -1
var standing_shape: CapsuleShape3D
var pending_target := Vector3.ZERO
var pending_flight_time := 0.0
@export var appearance: Appearance = preload("res://assets/characters/appearances/indian_male.tres")
signal focus_changed(value: bool)
var face: Node
var animator: AnimationPlayer
var visual: Node3D
var action_time := 0.0
var throw_delay := -1.0
var pending_velocity := Vector3.ZERO
var crouching := false
var sprinting := false
var current_clip := ""
var mobility := ""
var mobility_time := 0.0
var mobility_duration := 0.0
var mobility_cooldown := 0.0
var mobility_direction := Vector3.ZERO
var coyote_time := 0.0
var jump_buffer := 0.0
var skeleton: Skeleton3D
var body_shape: CollisionShape3D

func can_act() -> bool:
	return mobility.is_empty() and action_time <= 0 and health > 0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	var shape := CollisionShape3D.new()
	shape.name = "BodyShape"
	body_shape = shape
	standing_shape = CapsuleShape3D.new()
	standing_shape.radius = 0.35
	standing_shape.height = 1.78
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	visual = MODEL.instantiate()
	add_child(visual)
	visual.scale = Vector3.ONE * MODEL_SCALE
	skeleton = visual.find_child("Skeleton3D", true, false)
	animator = visual.find_child("AnimationPlayer", true, false)
	var library := preload("res://scripts/character_animations.gd").get_library(animator)
	for key in animator.get_animation_library_list():
		animator.remove_animation_library(key)
	animator.add_animation_library("", library)
	hand_bone = skeleton.find_bone("RightHand")
	face = preload("res://scripts/characters/character_face.gd").new()
	face.actor = self
	face.appearance = appearance
	add_child(face)
	play_clip("Idle")

func play_clip(clip: String, speed := 1.0, blend := 0.16) -> void:
	animator.speed_scale = speed
	if current_clip != clip:
		current_clip = clip
		animator.play(clip, blend)
	elif not animator.is_playing():
		animator.play(clip, blend)

func _physics_process(delta: float) -> void:
	if arena.finished or health <= 0:
		throw_delay = -1.0
		return
	if ammo == 0:
		empty_time += delta
		if empty_time >= EMERGENCY_DELAY:
			collect_ammo(1)
	else:
		empty_time = 0.0
	mobility_cooldown = maxf(0, mobility_cooldown - delta)
	action_time = maxf(0, action_time - delta)
	if not mobility.is_empty():
		process_mobility(delta)
		return
	if throw_delay >= 0:
		throw_delay -= delta
		if throw_delay < 0:
			focus_changed.emit(false)
			ammo = maxi(0, ammo - 1)
			var release := get_throw_origin()
			var obstruction := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.8, release, 1)
			var wall := get_world_3d().direct_space_state.intersect_ray(obstruction)
			if wall.is_empty():
				if pending_flight_time > 0:
					pending_velocity = (pending_target - release) / pending_flight_time + Vector3.UP * (THROW_GRAVITY * 0.5) * pending_flight_time
				throw_released.emit(release, pending_velocity)
			else:
				throw_blocked.emit(wall.position)
	var grounded := is_on_floor()
	coyote_time = 0.10 if grounded else maxf(0, coyote_time - delta)
	jump_buffer = maxf(0, jump_buffer - delta)
	var desired := Vector3.ZERO
	var facing: float = arena.yaw + PI if is_player else visual.rotation.y
	if not is_player and is_instance_valid(ai_controller.target_actor):
		var target_position: Vector3 = ai_controller.target_actor.position
		facing = atan2(target_position.x - position.x, target_position.z - position.z)
	var jumping := false
	if is_player:
		var input := Input.get_vector("left", "right", "forward", "back") if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Vector2.ZERO
		var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if captured and Input.is_action_just_pressed("jump"):
			jump_buffer = 0.12
		if captured and grounded and mobility_cooldown <= 0 and can_act() and not arena.charging:
			if Input.is_action_just_pressed("dodge_left") or Input.is_action_just_pressed("dodge_right"):
				var side := -1.0 if Input.is_action_just_pressed("dodge_left") else 1.0
				start_mobility("Dodge Left" if side < 0 else "Dodge Right", Basis(Vector3.UP, arena.yaw) * Vector3(side, 0, 0), 0.38)
				process_mobility(delta)
				return
			if Input.is_action_just_pressed("roll"):
				var direction := Vector3(input.x, 0, input.y) if input.length() > 0.1 else Vector3(0, 0, 1)
				start_mobility("Roll", Basis(Vector3.UP, arena.yaw) * direction.normalized(), 0.62)
				process_mobility(delta)
				return
			if Input.is_action_just_pressed("crouch") and Input.is_action_pressed("sprint") and input.y < -0.5 and Vector2(velocity.x, velocity.z).length() > 6.0:
				start_mobility("Slide", Vector3(velocity.x, 0, velocity.z).normalized(), 0.78)
				process_mobility(delta)
				return
		crouching = (captured and Input.is_action_pressed("crouch") and grounded) or not can_stand()
		set_low_profile(crouching)
		sprinting = Input.is_action_pressed("sprint") and input.y < -0.5 and not crouching and not arena.charging and action_time <= 0
		var speed := 2.2 if crouching else (8.5 if sprinting else (3.0 if arena.charging else 5.0))
		desired = Basis(Vector3.UP, arena.yaw) * Vector3(input.x, 0, input.y) * speed
		if coyote_time > 0 and jump_buffer > 0 and not crouching and (action_time <= 0 or current_clip == "Jump Land"):
			velocity.y = 7.0
			jumping = true
			coyote_time = 0
			jump_buffer = 0
	else:
		desired = ai_controller.tick(self, delta)
		if not mobility.is_empty():
			process_mobility(delta)
			return
	if action_time > 0 and current_clip in ["Overhand Throw", "Hit Chest", "Hit Head"]:
		desired *= 0.25
	var acceleration := 22.0 if grounded else 8.0
	if desired.length_squared() < 0.01:
		acceleration = 30.0 if grounded else 3.0
	velocity.x = move_toward(velocity.x, desired.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, desired.z, acceleration * delta)
	if not grounded:
		velocity.y -= 22.0 * delta
	elif not jumping:
		velocity.y = -0.5
	visual.rotation.y = lerp_angle(visual.rotation.y, facing, 1.0 - exp(-14.0 * delta))
	move_and_slide()
	position = arena.environment_builder.constrain_position(position)
	if jumping:
		play_clip("Jump Start", 2.6, 0.08)
	elif not grounded and is_on_floor():
		play_clip("Jump Land", 2.5, 0.08)
		action_time = 0.18
	elif not is_on_floor():
		if current_clip != "Jump Start" or animator.current_animation_position > 0.14:
			play_clip("Jump", 1.0, 0.12)
	elif action_time <= 0:
		update_locomotion()

func update_locomotion() -> void:
	var horizontal := Vector3(velocity.x, 0, velocity.z)
	var speed := horizontal.length()
	if speed < 0.18:
		play_clip("Crouch Idle" if crouching else "Idle")
		return
	var local := Basis(Vector3.UP, visual.rotation.y).inverse() * horizontal
	var angle := atan2(-local.x, local.z)
	var index := posmod(roundi(angle / (PI / 4.0)), 8)
	var directions := ["Forward", "Forward Right", "Right", "Backward Right", "Backward", "Backward Left", "Left", "Forward Left"]
	var prefix := "Crouch" if crouching else ("Walk" if speed < 3.3 else "Jog")
	var clip: String = prefix + " " + directions[index]
	if sprinting and index == 0:
		clip = "Sprint"
	var reference_speed := 2.2 if crouching else (8.5 if clip == "Sprint" else (2.8 if prefix == "Walk" else 5.0))
	play_clip(clip, clampf(speed / reference_speed, 0.65, 1.35), 0.2)

func begin_throw(initial: Vector3) -> void:
	if not can_throw():
		return
	focus_changed.emit(true)
	pending_flight_time = 0
	pending_velocity = initial
	throw_delay = 0.42
	action_time = 0.85
	play_clip("Overhand Throw", 1.25, 0.08)

func take_hit(head_hit := false) -> void:
	if arena.finished or health <= 0:
		return
	health = maxi(0, health - 1)
	health_changed.emit(health)
	if not is_player:
		focus_changed.emit(false)
	hit_received.emit(head_hit)
	arena.message = tr("You were hit!") if is_player else tr("Opponent hit!")
	if health == 0:
		throw_delay = -1
		mobility = ""
		velocity = Vector3.ZERO
		collision_layer = 0
		play_clip("Death 01", 1.0, 0.12)
		defeated.emit()
	else:
		mobility = ""
		throw_delay = -1.0
		focus_changed.emit(is_player and arena.charging)
		action_time = 0.35
		play_clip("Hit Head" if head_hit else "Hit Chest", 1.5, 0.06)

func finish_round(won: bool) -> void:
	focus_changed.emit(false)
	if health <= 0:
		return
	mobility = ""
	throw_delay = -1.0
	velocity = Vector3.ZERO
	play_clip("Celebration" if won else "Death 01", 1.0, 0.12)

func start_mobility(clip: String, direction: Vector3, duration: float) -> void:
	mobility = clip
	mobility_direction = direction
	mobility_time = duration
	mobility_duration = duration
	mobility_cooldown = duration + 0.9
	jump_buffer = 0
	coyote_time = 0
	sprinting = false
	throw_delay = -1
	if clip == "Roll":
		visual.rotation.y = atan2(direction.x, direction.z)
	set_low_profile(clip in ["Roll", "Slide"])
	var animation := "Slide Start" if clip == "Slide" else clip
	play_clip(animation, animator.get_animation(animation).length / (0.20 if clip == "Slide" else duration), 0.06)

func process_mobility(delta: float) -> void:
	mobility_time = maxf(0, mobility_time - delta)
	var progress := 1.0 - mobility_time / mobility_duration
	var speed := lerpf(12.0, 3.0, progress) if mobility == "Slide" else (10.5 if mobility.begins_with("Dodge") else 8.5)
	var horizontal := mobility_direction * speed
	if mobility == "Roll":
		# Recover while still in the roll animation, rather than carrying full
		# roll momentum into a short jog/walk/idle transition afterwards.
		var recovery_velocity := Vector3.ZERO
		if is_player and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var input := Input.get_vector("left", "right", "forward", "back")
			var recovery_speed := 2.2 if Input.is_action_pressed("crouch") or not can_stand() else (8.5 if Input.is_action_pressed("sprint") and input.y < -0.5 else 5.0)
			recovery_velocity = Basis(Vector3.UP, arena.yaw) * Vector3(input.x, 0, input.y) * recovery_speed
		horizontal = horizontal.lerp(recovery_velocity, smoothstep(0.55, 1.0, progress))
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity.y = -0.5 if is_on_floor() else velocity.y - 22.0 * delta
	move_and_slide()
	position = arena.environment_builder.constrain_position(position)
	if mobility == "Slide" and progress > 0.25 and current_clip == "Slide Start":
		play_clip("Slide", 2.0, 0.05)
	# Swept character collision stops the maneuver at walls; never teleport.
	var blocked := false
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_normal().dot(mobility_direction) < -0.5:
			blocked = true
	if mobility_time <= 0 or blocked:
		var was_slide := mobility == "Slide"
		mobility = ""
		crouching = not can_stand() or Input.is_action_pressed("crouch")
		set_low_profile(crouching)
		if was_slide and not crouching and is_on_floor():
			play_clip("Slide Exit", 2.5, 0.08)
			action_time = 0.18
		else:
			update_locomotion()

func set_low_profile(low: bool) -> void:
	var capsule: CapsuleShape3D = body_shape.shape
	var height := 0.95 if low else 1.8
	if is_equal_approx(capsule.height, height):
		return
	capsule.height = height
	body_shape.position.y = capsule.height * 0.5

func can_stand() -> bool:
	if body_shape.shape.height > 1.7:
		return true
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = standing_shape
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 0.91)
	query.collision_mask = 3
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func get_throw_origin() -> Vector3:
	var hand := hand_bone
	var origin := global_position + Vector3.UP * (0.8 if crouching else 1.35)
	if hand >= 0:
		origin = (skeleton.global_transform * skeleton.get_bone_global_pose(hand)).origin
	var forward: Vector3 = Vector3(-sin(arena.yaw), 0, -cos(arena.yaw)) if is_player else visual.basis.z.normalized()
	return origin + forward * 0.28

func receive_projectile(point: Vector3, source: Node3D = null) -> void:
	if source != null and source.team_id == team_id:
		return
	var head_hit: bool = point.y >= global_position.y + body_shape.shape.height * 0.72
	take_hit(head_hit)

func can_throw() -> bool:
	return can_act() and ammo > 0

func collect_ammo(amount: int) -> bool:
	if health <= 0 or arena.finished or ammo >= MAX_AMMO:
		return false
	ammo = mini(MAX_AMMO, ammo + amount)
	empty_time = 0
	return true


func begin_targeted_throw(target: Vector3, flight_time: float) -> void:
	if not can_throw():
		return
	begin_throw(Vector3.ZERO)
	pending_target = target
	pending_flight_time = maxf(0.1, flight_time)
