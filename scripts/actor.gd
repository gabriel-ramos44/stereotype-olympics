extends CharacterBody3D

const MODEL = preload("res://assets/reanimated-char/character-medium.glb")
const MODEL_SCALE := 0.48
var arena: Node3D
var is_player := false
const MAX_HEALTH := 3
var health := MAX_HEALTH
var animator: AnimationPlayer
var visual: Node3D
var base_position := Vector3.ZERO
var time := 0.0
var attack_timer := 3.0
var action_time := 0.0
var throw_delay := -1.0
var pending_velocity := Vector3.ZERO
var pending_offset := Vector3.ZERO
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
var body_shape: CollisionShape3D

func can_throw() -> bool:
	return mobility.is_empty() and action_time <= 0 and health > 0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	var shape := CollisionShape3D.new()
	shape.name = "BodyShape"
	body_shape = shape
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	add_child(shape)
	visual = MODEL.instantiate()
	add_child(visual)
	visual.scale = Vector3.ONE * MODEL_SCALE
	animator = visual.find_child("AnimationPlayer", true, false)
	# Duplicate only the gameplay clips: imported resources stay untouched.
	var library := AnimationLibrary.new()
	var clips := ["Idle", "Sprint", "Crouch Idle", "Jump Start", "Jump", "Jump Land", "Overhand Throw", "Hit Chest", "Death 01", "Celebration", "Dodge Left", "Dodge Right", "Roll", "Slide Start", "Slide", "Slide Exit"]
	for prefix in ["Walk", "Jog", "Crouch"]:
		for direction in ["Forward", "Backward", "Left", "Right", "Forward Left", "Forward Right", "Backward Left", "Backward Right"]:
			clips.append(prefix + " " + direction)
	for key in clips:
		assert(animator.has_animation(key), "Missing Cinevva clip: " + key)
		var clip: Animation = animator.get_animation(key).duplicate()
		clip.loop_mode = Animation.LOOP_LINEAR if key.begins_with("Walk") or key.begins_with("Jog") or key.begins_with("Crouch") or key in ["Idle", "Sprint", "Jump"] else Animation.LOOP_NONE
		library.add_animation(key, clip)
	for key in animator.get_animation_library_list():
		animator.remove_animation_library(key)
	animator.add_animation_library("", library)
	var skin := StandardMaterial3D.new()
	skin.albedo_texture = load("res://assets/kenney_animated-characters-protagonists/Skins/indian-male-1.png")
	skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	for mesh in visual.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = skin
	base_position = position
	play_clip("Idle")

func play_clip(clip: String, speed := 1.0, blend := 0.16) -> void:
	animator.speed_scale = speed
	if current_clip != clip:
		current_clip = clip
		animator.play(clip, blend)

func _physics_process(delta: float) -> void:
	if arena.finished:
		throw_delay = -1.0
		return
	time += delta
	mobility_cooldown = maxf(0, mobility_cooldown - delta)
	action_time = maxf(0, action_time - delta)
	if not mobility.is_empty():
		process_mobility(delta)
		return
	if throw_delay >= 0:
		throw_delay -= delta
		if throw_delay < 0:
			arena.spawn_projectile(global_position + pending_offset, pending_velocity, self)
	var grounded := is_on_floor()
	coyote_time = 0.10 if grounded else maxf(0, coyote_time - delta)
	jump_buffer = maxf(0, jump_buffer - delta)
	var desired := Vector3.ZERO
	var facing: float = arena.yaw + PI if is_player else atan2(arena.player.position.x - position.x, arena.player.position.z - position.z)
	var jumping := false
	if is_player:
		var input := Input.get_vector("left", "right", "forward", "back") if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Vector2.ZERO
		var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if captured and Input.is_action_just_pressed("jump"):
			jump_buffer = 0.12
		if captured and grounded and mobility_cooldown <= 0 and can_throw() and not arena.charging:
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
		if coyote_time > 0 and jump_buffer > 0 and not crouching and action_time <= 0:
			velocity.y = 7.0
			jumping = true
			coyote_time = 0
			jump_buffer = 0
	else:
		var goal := base_position + Vector3(sin(time * 0.65) * 4.0, 0, cos(time * 0.45) * 1.5)
		desired = ((goal - position) * 2.0).limit_length(4.0)
		desired.y = 0
		attack_timer -= delta
		if attack_timer <= 0 and action_time <= 0:
			attack_timer = randf_range(2.5, 3.8)
			var origin := position + Vector3.UP * 1.35
			var target: Vector3 = arena.player.position + Vector3.UP * 0.7
			var flight_time := clampf(origin.distance_to(target) / 10.0, 0.75, 1.8)
			arena.launch(origin, (target - origin) / flight_time + Vector3.UP * 9.0 * flight_time, self)
	if action_time > 0 and current_clip in ["Overhand Throw", "Hit Chest"]:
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
	position.x = clampf(position.x, -11.5, 11.5)
	position.z = clampf(position.z, -16.5, 16.5)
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

func begin_throw(origin: Vector3, initial: Vector3) -> void:
	if not can_throw():
		return
	pending_offset = origin - global_position
	pending_velocity = initial
	throw_delay = 0.42
	action_time = 0.85
	play_clip("Overhand Throw", 1.25, 0.08)

func take_hit() -> void:
	if arena.finished:
		return
	health = maxi(0, health - 1)
	arena.message = "Você foi atingido!" if is_player else "Acertou o adversário!"
	arena.refresh_hud()
	if health == 0:
		arena.end_round(not is_player)
	else:
		mobility = ""
		throw_delay = -1.0
		action_time = 0.35
		play_clip("Hit Chest", 1.5, 0.06)

func finish_round(won: bool) -> void:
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
	position.x = clampf(position.x, -11.5, 11.5)
	position.z = clampf(position.z, -16.5, 16.5)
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
	capsule.height = 0.95 if low else 1.8
	body_shape.position.y = capsule.height * 0.5

func can_stand() -> bool:
	if body_shape.shape.height > 1.7:
		return true
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.78
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 0.91)
	query.collision_mask = 3
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()






