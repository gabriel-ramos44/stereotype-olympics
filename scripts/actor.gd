extends CharacterBody3D

const Appearance = preload("res://scripts/characters/character_appearance.gd")
const Daylight = preload("res://scripts/characters/daylight_appearance.gd")

const MODEL = preload("res://assets/reanimated-char/character-medium.glb")
const BODY_MESH = preload("res://assets/characters/body.res")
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
## Sent before the defeat, so the last heart also counts for its thrower.
signal damaged(source: CharacterBody3D)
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
signal effort_changed(level: int)
signal result_presented(won: bool)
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
var throw_stride: Animation
var stride_phase := 0.0
var stride_rate := 0.0
var stride_weight := 0.0
var stride_tracks := {}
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
	face = preload("res://scripts/characters/character_face.gd").new()
	face.actor = self
	face.appearance = appearance
	effort_changed.connect(face.on_effort)
	result_presented.connect(face.on_result)
	const ModularLook = preload("res://scripts/characters/base15_appearance.gd")
	var modular := appearance is ModularLook
	if modular:
		visual = preload("res://assets/characters/base15.scn").instantiate()
		visual.external_animation = true
		visual.appearance = appearance
		visual.face = face
	else:
		visual = MODEL.instantiate()
	add_child(visual)
	visual.scale = Vector3.ONE * MODEL_SCALE
	skeleton = visual.find_child("Skeleton3D", true, false)
	animator = visual.find_child("AnimationPlayer", true, false)
	var library := preload("res://scripts/characters/base15_animation.gd").shared_clips() if modular else preload("res://scripts/character_animations.gd").get_library(animator, skeleton)
	for key in animator.get_animation_library_list():
		animator.remove_animation_library(key)
	animator.add_animation_library("", library)
	animator.mixer_applied.connect(apply_throw_stride)
	hand_bone = skeleton.find_bone("RightHand")
	if not modular:
		apply_legacy_look()
	play_clip("Idle")

func apply_legacy_look() -> void:
	add_child(face)
	# The face identifies the original skin material before the mesh swap.
	if appearance.portrait_outfit_mesh:
		Daylight.apply(visual, skeleton, face.material, appearance)
	else:
		for body in skeleton.find_children("*", "MeshInstance3D", false, false):
			if body.material_override == face.material:
				body.mesh = BODY_MESH

func play_clip(clip: String, speed := 1.0, blend := 0.16) -> void:
	animator.speed_scale = speed
	if current_clip != clip:
		current_clip = clip
		animator.play(clip, blend)
	elif not animator.is_playing():
		animator.play(clip, blend)

var network_controlled := false
var net_move := Vector2.ZERO
var net_yaw := 0.0
var net_charging := false
var net_held := 0
var net_pressed := 0
const NET_KEYS := {"jump": 1, "sprint": 2, "crouch": 4, "dodge_left": 8, "dodge_right": 16, "roll": 32}

func human_controlled() -> bool:
	return is_player or network_controlled

func input_captured() -> bool:
	return network_controlled or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func movement_input() -> Vector2:
	return net_move if network_controlled else Input.get_vector("left", "right", "forward", "back")

func control_yaw() -> float:
	return net_yaw if network_controlled else arena.yaw

func control_charging() -> bool:
	return net_charging if network_controlled else arena.charging

func held(action: String) -> bool:
	return bool(net_held & NET_KEYS[action]) if network_controlled else Input.is_action_pressed(action)

func pressed(action: String) -> bool:
	return bool(net_pressed & NET_KEYS[action]) if network_controlled else Input.is_action_just_pressed(action)

func _physics_process(delta: float) -> void:
	if arena.countdown_left > 0:
		return
	if arena.finished or health <= 0:
		throw_delay = -1.0
		settle(delta)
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
	var facing: float = control_yaw() + PI if human_controlled() else visual.rotation.y
	if not human_controlled() and is_instance_valid(ai_controller.target_actor):
		var target_position: Vector3 = ai_controller.target_actor.position
		facing = atan2(target_position.x - position.x, target_position.z - position.z)
	var jumping := false
	if human_controlled():
		var input := movement_input() if input_captured() else Vector2.ZERO
		var captured := input_captured()
		if captured and pressed("jump"):
			jump_buffer = 0.12
		if captured and grounded and mobility_cooldown <= 0 and can_act() and not control_charging():
			if pressed("dodge_left") or pressed("dodge_right"):
				var side := -1.0 if pressed("dodge_left") else 1.0
				start_mobility("Dodge Left" if side < 0 else "Dodge Right", Basis(Vector3.UP, control_yaw()) * Vector3(side, 0, 0), 0.38)
				process_mobility(delta)
				return
			if pressed("roll"):
				var direction := Vector3(input.x, 0, input.y) if input.length() > 0.1 else Vector3(0, 0, 1)
				start_mobility("Roll", Basis(Vector3.UP, control_yaw()) * direction.normalized(), 0.62)
				process_mobility(delta)
				return
			if pressed("crouch") and held("sprint") and input.y < -0.5 and Vector2(velocity.x, velocity.z).length() > 6.0:
				start_mobility("Slide", Vector3(velocity.x, 0, velocity.z).normalized(), 0.78)
				process_mobility(delta)
				return
		crouching = (captured and held("crouch") and grounded) or not can_stand()
		set_low_profile(crouching)
		sprinting = held("sprint") and input.y < -0.5 and not crouching and not control_charging() and action_time <= 0
		var speed := 2.2 if crouching else (8.5 if sprinting else (3.0 if control_charging() else 5.0))
		desired = Basis(Vector3.UP, control_yaw()) * Vector3(input.x, 0, input.y) * speed
		if coyote_time > 0 and jump_buffer > 0 and not crouching and (action_time <= 0 or current_clip == "Jump Land"):
			velocity.y = 7.0
			jumping = true
			coyote_time = 0
			jump_buffer = 0
	else:
		crouching = not can_stand()
		set_low_profile(crouching)
		desired = ai_controller.tick(self, delta)
		if not mobility.is_empty():
			process_mobility(delta)
			return
	if action_time > 0 and current_clip in ["Overhand Throw", "Hit Chest", "Hit Head"]:
		desired *= 0.25
	visual.rotation.y = lerp_angle(visual.rotation.y, facing, 1.0 - exp(-14.0 * delta))
	preload("res://scripts/characters/ground_motion.gd").step(self, desired, delta, grounded, jumping)
	if action_time > 0:
		if current_clip == "Overhand Throw":
			update_locomotion(0.0, get_real_velocity(), true)
			var target_weight := 1.0 if is_on_floor() and stride_rate > 0.0 else 0.0
			stride_weight = move_toward(stride_weight, target_weight, delta * 10.0)
			if throw_stride:
				stride_phase = fposmod(stride_phase + delta * stride_rate / throw_stride.length, 1.0)
		return
	if jumping:
		if sprinting:
			play_clip("Ninja Jump Start", 2.8, 0.06)
		else:
			play_clip("Jump Start", 3.6, 0.06)
	elif not grounded and is_on_floor():
		if Vector2(velocity.x, velocity.z).length() > 1.0:
			update_locomotion(0.10)
		else:
			play_clip("Jump Land", 3.0, 0.06)
	elif not is_on_floor():
		if current_clip in ["Ninja Jump Start", "Ninja Jump Idle"]:
			if velocity.y <= 0:
				play_clip("Ninja Jump Idle", 3.0, 0.09)
		elif current_clip != "Jump Start" or velocity.y <= 0:
			play_clip("Jump", 3.0, 0.09)
	elif current_clip != "Jump Land" or desired.length_squared() > 0.01 or animator.current_animation_position >= 0.58 or not animator.is_playing():
		update_locomotion()

func update_locomotion(blend := 0.2, movement := velocity, for_throw := false) -> void:
	var horizontal := Vector3(movement.x, 0, movement.z)
	var speed := horizontal.length()
	if speed < 0.18:
		if for_throw:
			stride_rate = 0.0
			return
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
	if for_throw:
		throw_stride = animator.get_animation(clip)
		stride_rate = clampf(speed / reference_speed, 0.15, 1.35)
		return
	play_clip(clip, clampf(speed / reference_speed, 0.65, 1.35), blend)

# The full-body throw supplies the upper pose and the stationary follow-through.
# Sample only the pelvis and leg tracks after the mixer evaluates that pose.
func apply_throw_stride() -> void:
	if current_clip != "Overhand Throw" or not throw_stride or stride_weight <= 0.0:
		return
	if not stride_tracks.has(throw_stride):
		var tracks := {}
		for i in throw_stride.get_track_count():
			var path := throw_stride.track_get_path(i)
			if path.get_subname_count() != 1:
				continue
			var bone_name := String(path.get_subname(0))
			if bone_name in ["Hips", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToes", "RightUpLeg", "RightLeg", "RightFoot", "RightToes"]:
				tracks[i] = skeleton.find_bone(bone_name)
		stride_tracks[throw_stride] = tracks
	var time := stride_phase * throw_stride.length
	for i: int in stride_tracks[throw_stride]:
		var bone: int = stride_tracks[throw_stride][i]
		match throw_stride.track_get_type(i):
			Animation.TYPE_ROTATION_3D:
				skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(throw_stride.rotation_track_interpolate(i, time), stride_weight))
			Animation.TYPE_POSITION_3D:
				skeleton.set_bone_pose_position(bone, skeleton.get_bone_pose_position(bone).lerp(throw_stride.position_track_interpolate(i, time), stride_weight))

func begin_throw(initial: Vector3) -> void:
	if not can_throw():
		return
	focus_changed.emit(true)
	pending_flight_time = 0
	pending_velocity = initial
	throw_delay = 0.42
	action_time = 0.85
	throw_stride = null
	stride_weight = 0.0
	stride_phase = animator.current_animation_position / animator.current_animation_length if animator.is_playing() and animator.current_animation_length > 0 else 0.0
	play_clip("Overhand Throw", 1.25, 0.08)

func take_hit(head_hit := false, source: CharacterBody3D = null) -> void:
	if arena.finished or health <= 0:
		return
	health = maxi(0, health - 1)
	health_changed.emit(health)
	if not is_player:
		focus_changed.emit(false)
	hit_received.emit(head_hit)
	damaged.emit(source)
	arena.message = tr("You were hit!") if is_player else tr("Opponent hit!")
	if health == 0:
		throw_delay = -1
		mobility = ""
		velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 1
		play_clip("Death 01", 1.0, 0.12)
		defeated.emit()
	else:
		mobility = ""
		throw_delay = -1.0
		focus_changed.emit(human_controlled() and control_charging())
		action_time = 0.35
		play_clip("Hit Head" if head_hit else "Hit Chest", 1.5, 0.06)

func finish_round(won: bool) -> void:
	focus_changed.emit(false)
	if health <= 0:
		return
	result_presented.emit(won)
	mobility = ""
	throw_delay = -1.0
	velocity = Vector3.ZERO
	play_clip("Celebration" if won else "Idle", 1.0, 0.12)

# Whoever is defeated or stopped in the air still reaches the ground.
func settle(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 22.0 * delta
		move_and_slide()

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
	# The hips finish rotating around frame 28 of the 44-frame Cinevva roll.
	# Match the end of the impulse to foot contact in that clip.
	var rolling := mobility == "Roll"
	var recovery_start := 0.45 if rolling else 0.55
	var foot_contact := 0.64 if rolling else 1.0
	if mobility != "Slide" and progress > recovery_start:
		var recovery_velocity := Vector3.ZERO
		if human_controlled() and input_captured():
			var input := movement_input()
			crouching = held("crouch") or not can_stand()
			sprinting = held("sprint") and input.y < -0.5 and not crouching and not control_charging()
			var recovery_speed := 2.2 if crouching else (8.5 if sprinting else (3.0 if control_charging() else 5.0))
			recovery_velocity = Basis(Vector3.UP, control_yaw()) * Vector3(input.x, 0, input.y) * recovery_speed
		horizontal = horizontal.lerp(recovery_velocity, smoothstep(recovery_start, foot_contact, progress))
		if rolling and progress >= foot_contact:
			update_locomotion(0.08, recovery_velocity)
		elif not rolling and mobility_time <= 0.10 and recovery_velocity.length_squared() > 0.04:
			update_locomotion(0.10, recovery_velocity)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity.y = -0.5 if is_on_floor() else velocity.y - 22.0 * delta
	move_and_slide()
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
		crouching = not can_stand() or (human_controlled() and input_captured() and held("crouch"))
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
	var forward: Vector3 = Vector3(-sin(control_yaw()), 0, -cos(control_yaw())) if human_controlled() else visual.basis.z.normalized()
	return origin + forward * 0.28

func receive_projectile(point: Vector3, source: Node3D = null) -> void:
	if source == self:
		return
	var head_hit: bool = point.y >= global_position.y + body_shape.shape.height * 0.72
	take_hit(head_hit, source)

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
