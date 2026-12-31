extends CharacterBody3D

const Motion = preload("res://scripts/characters/ground_motion.gd")
const Appearance = preload("res://scripts/characters/character_appearance.gd")
const MODEL = preload("res://assets/reanimated-char/character-medium.glb")
const WINDUP := 0.28
const RECOVERY := 0.32
const COOLDOWN := 2.0
const IMPULSE := 2.6
const STAGGER := 0.18
const PROTECTION := 1.4
const KNOCKDOWN_DURATION := preload("res://scripts/characters/contact/push_fall_animations.gd").DURATION
const FallAnimations = preload("res://scripts/characters/contact/push_fall_animations.gd")
static var library: AnimationLibrary

signal push_requested(source: CharacterBody3D, direction: Vector3)
signal push_started(source: CharacterBody3D, direction: Vector3)
signal pushed(source: CharacterBody3D)
signal knocked_down
signal recovered
signal hit_received(head_hit: bool)
signal focus_changed(value: bool)

@export var appearance: Appearance = preload("res://assets/characters/appearances/indian_male.tres")
var is_player := false
var team_id := 0
# Face presentation uses health to decide whether blinking is enabled; no damage here.
var health := 1
var visual: Node3D
var animator: AnimationPlayer
var current_clip := ""
var move_input := Vector2.ZERO
var view_yaw := 0.0
var wants_sprint := false
var wants_crouch := false
var jump_buffer := 0.0
var coyote_time := 0.0
var cooldown := 0.0
var push_windup := WINDUP
var push_recovery := RECOVERY
var push_cooldown := COOLDOWN
var push_move_scale := 0.8
var action_time := 0.0
var release_time := -1.0
var stagger_time := 0.0
var protection_time := 0.0
var knockdown_time := 0.0
var knockdown_duration := KNOCKDOWN_DURATION
var knockdown_extra_hold := 0.0
var push_direction := Vector3.ZERO
var crouching := false
var sprinting := false
var body_shape: CollisionShape3D
var standing_shape: CapsuleShape3D
var face: Node
var active := false
var push_pose: SkeletonModifier3D
var grab: Node

func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	# Other characters collide, but must never carry us as moving platforms.
	platform_floor_layers = 1
	body_shape = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.36
	capsule.height = 1.8
	body_shape.shape = capsule
	body_shape.position.y = 0.9
	add_child(body_shape)
	standing_shape = CapsuleShape3D.new()
	standing_shape.radius = 0.35
	standing_shape.height = 1.78
	const ModularLook = preload("res://scripts/characters/base15_appearance.gd")
	var modular := appearance is ModularLook
	face = preload("res://scripts/characters/character_face.gd").new()
	face.actor = self
	face.appearance = appearance
	if modular:
		visual = preload("res://assets/characters/base15.scn").instantiate()
		visual.external_animation = true
		visual.appearance = appearance
		visual.face = face
	else:
		visual = MODEL.instantiate()
	visual.scale = Vector3.ONE * 0.48
	add_child(visual)
	animator = visual.find_child("AnimationPlayer", true, false)
	if library == null:
		var donor: Node = preload("res://assets/characters/animation_rig.scn").instantiate() if modular else visual
		var source: AnimationPlayer = donor.find_child("AnimationPlayer",true,false)
		library = AnimationLibrary.new()
		var clips := ["Idle", "Sprint", "Crouch Idle", "Jump Start", "Jump", "Jump Land", "Ninja Jump Start", "Ninja Jump Idle"]
		for prefix in ["Walk", "Jog", "Crouch"]:
			for direction in ["Forward", "Forward Right", "Right", "Backward Right", "Backward", "Backward Left", "Left", "Forward Left"]:
				clips.append(prefix + " " + direction)
		for key: String in clips:
			var animation := source.get_animation(key).duplicate() as Animation
			animation.loop_mode = Animation.LOOP_LINEAR if key.begins_with("Walk") or key.begins_with("Jog") or key.begins_with("Crouch") or key in ["Idle", "Sprint", "Jump", "Ninja Jump Idle"] else Animation.LOOP_NONE
			library.add_animation(key, animation)
		FallAnimations.add_to(library, source)
		if modular:
			donor.free()
	for key in animator.get_animation_library_list():
		animator.remove_animation_library(key)
	animator.add_animation_library("", library)
	var skeleton: Skeleton3D = visual.find_child("Skeleton3D", true, false)
	push_pose = preload("res://scripts/characters/contact/push_pose.gd").new()
	push_pose.actor = self
	skeleton.add_child(push_pose)
	if not modular:
		add_child(face)
	grab = preload("res://scripts/characters/contact/grab_action.gd").new()
	grab.actor = self
	add_child(grab)
	play_clip("Idle")

func play_clip(clip: String, speed := 1.0, blend := 0.16) -> void:
	animator.speed_scale = speed
	if current_clip != clip or not animator.is_playing():
		current_clip = clip
		animator.play(clip, blend)

func request_push(aim := Vector3.ZERO) -> bool:
	if not active or cooldown > 0 or action_time > 0 or stagger_time > 0 or knockdown_time > 0 or grab.busy() or not is_on_floor():
		return false
	cooldown = push_cooldown
	action_time = push_windup + push_recovery
	release_time = push_windup
	push_direction = aim.normalized() if aim.length_squared() > 0.01 else Basis(Vector3.UP, view_yaw) * Vector3.FORWARD
	visual.rotation.y = atan2(push_direction.x, push_direction.z)
	push_pose.begin_push(push_direction)
	push_started.emit(self, push_direction)
	return true

func receive_push(source: CharacterBody3D, direction: Vector3, knockdown := false, recovery_variant := 0) -> bool:
	if not active or source == self or source.team_id == team_id or protection_time > 0:
		return false
	grab.interrupt()
	release_time = -1.0
	action_time = 0.0
	stagger_time = STAGGER
	protection_time = PROTECTION
	# Brief nudge: retain running momentum and facing instead of launching the body.
	velocity.x = velocity.x * 0.75 + direction.x * IMPULSE
	velocity.z = velocity.z * 0.75 + direction.z * IMPULSE
	push_pose.react(direction)
	if knockdown and is_on_floor():
		var variant := clampi(recovery_variant, 0, FallAnimations.EXTRA_HOLDS.size() - 1)
		knockdown_extra_hold = FallAnimations.EXTRA_HOLDS[variant]
		knockdown_duration = KNOCKDOWN_DURATION + knockdown_extra_hold
		knockdown_time = knockdown_duration
		stagger_time = 0.0
		jump_buffer = 0.0
		protection_time = maxf(PROTECTION, knockdown_duration + 0.8)
		body_shape.shape.height = 0.95
		body_shape.position.y = 0.475
		var forward: Vector3 = visual.global_basis.z.normalized()
		var forward_clip := forward.dot(direction) > 0.0
		push_pose.begin_fall(direction, forward_clip)
		play_clip(FallAnimations.clip_name(forward_clip, variant), 1.0, 0.06)
		knocked_down.emit()
	hit_received.emit(false)
	pushed.emit(source)
	return true

func knockdown_pose_time() -> float:
	return FallAnimations.pose_time(knockdown_duration - knockdown_time, knockdown_extra_hold)

func _physics_process(delta: float) -> void:
	if not active:
		return
	grab.tick(delta)
	cooldown = maxf(0.0, cooldown - delta)
	protection_time = maxf(0.0, protection_time - delta)
	action_time = maxf(0.0, action_time - delta)
	if release_time >= 0:
		release_time -= delta
		if release_time < 0:
			push_requested.emit(self, push_direction)
	var grounded := is_on_floor()
	if knockdown_time > 0:
		knockdown_time = maxf(0.0, knockdown_time - delta)
		Motion.step(self, Vector3.ZERO, delta, grounded, false)
		if knockdown_time <= 0:
			push_pose.end_fall()
			recovered.emit()
		return
	stagger_time = maxf(0.0, stagger_time - delta)
	coyote_time = 0.10 if grounded else maxf(0.0, coyote_time - delta)
	jump_buffer = maxf(0.0, jump_buffer - delta)
	crouching = (wants_crouch and grounded and not grab.busy()) or not can_stand()
	var height := 0.95 if crouching else 1.8
	if not is_equal_approx(body_shape.shape.height, height):
		body_shape.shape.height = height
		body_shape.position.y = height * 0.5
	sprinting = wants_sprint and move_input.y < -0.5 and not crouching and (not grab.busy() or grab.is_approaching())
	var speed := 2.2 if crouching else (8.5 if sprinting else 5.0)
	var desired := Basis(Vector3.UP, view_yaw) * Vector3(move_input.x, 0, move_input.y).limit_length() * speed
	if action_time > 0:
		desired *= push_move_scale
	if stagger_time > 0:
		desired *= 0.7
	if grab.busy():
		if grab.is_approaching():
			desired = grab.approach_motion(desired)
		else:
			desired *= 0.35 if grab.is_held() else 0.60
			desired = grab.pulling_motion(desired, delta)
			desired = grab.resist_separation(desired)
			velocity = grab.resist_separation(velocity)
		jump_buffer = 0.0
	var jumping: bool = coyote_time > 0 and jump_buffer > 0 and not crouching and action_time <= 0 and not grab.busy()
	if jumping:
		velocity.y = 7.0
		jump_buffer = 0.0
		coyote_time = 0.0
	if action_time <= 0:
		var facing := atan2(grab.direction.x, grab.direction.z) if grab.is_holding() else view_yaw + PI
		visual.rotation.y = lerp_angle(visual.rotation.y, facing, 1.0 - exp(-14.0 * delta))
	Motion.step(self, desired, delta, grounded, jumping)
	if jumping:
		play_clip("Ninja Jump Start" if sprinting else "Jump Start", 2.8 if sprinting else 3.6, 0.06)
	elif not is_on_floor():
		if current_clip in ["Ninja Jump Start", "Ninja Jump Idle"]:
			if velocity.y <= 0:
				play_clip("Ninja Jump Idle", 3.0, 0.09)
		elif current_clip != "Jump Start" or velocity.y <= 0:
			play_clip("Jump", 3.0, 0.09)
	elif not grounded and desired.length_squared() < 1.0:
		play_clip("Jump Land", 3.0, 0.06)
	elif current_clip != "Jump Land" or desired.length_squared() > 0.01 or not animator.is_playing():
		update_locomotion()

func update_locomotion() -> void:
	var horizontal := Vector3(velocity.x, 0, velocity.z)
	var speed := horizontal.length()
	if speed < 0.18:
		play_clip("Crouch Idle" if crouching else "Idle")
		return
	var local := Basis(Vector3.UP, visual.rotation.y).inverse() * horizontal
	var index := posmod(roundi(atan2(-local.x, local.z) / (PI / 4.0)), 8)
	var directions := ["Forward", "Forward Right", "Right", "Backward Right", "Backward", "Backward Left", "Left", "Forward Left"]
	var prefix := "Crouch" if crouching else ("Walk" if speed < 3.3 else "Jog")
	var clip: String = "Sprint" if sprinting and index == 0 else prefix + " " + directions[index]
	var reference := 2.2 if crouching else (8.5 if clip == "Sprint" else (2.8 if prefix == "Walk" else 5.0))
	play_clip(clip, clampf(speed / reference, 0.65, 1.35))

func can_stand() -> bool:
	if body_shape.shape.height > 1.7:
		return true
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = standing_shape
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 0.91)
	query.collision_mask = 3
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func reset_at(at: Vector3) -> void:
	grab.reset()
	position = at
	velocity = Vector3.ZERO
	cooldown = 0.0
	action_time = 0.0
	release_time = -1.0
	stagger_time = 0.0
	protection_time = 0.0
	knockdown_time = 0.0
	knockdown_duration = KNOCKDOWN_DURATION
	knockdown_extra_hold = 0.0
	body_shape.shape.height = 1.8
	body_shape.position.y = 0.9
	crouching = false
	jump_buffer = 0.0
	coyote_time = 0.0
	wants_sprint = false
	wants_crouch = false
	move_input = Vector2.ZERO
	push_pose.clear()
	face.on_focus_changed(false)
	face.recover()
	current_clip = ""
	play_clip("Idle", 1.0, 0.0)
	animator.advance(0.0)
