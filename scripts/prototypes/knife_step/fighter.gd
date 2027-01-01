extends "res://scripts/prototypes/knife_step/fighter_body.gd"

signal landed(source: CharacterBody3D, victim: CharacterBody3D)
signal swung
signal cut_started
signal stepped
signal close_call(target: CharacterBody3D, point: Vector3)
var opponents: Array[CharacterBody3D] = []

var near_left := 0.0
var near_side := 0.0
var clash_left := 0.0
var clash_origin := Vector3.ZERO
var clash_rotation := Basis.IDENTITY
var impact_pending := false
var impact_target: CharacterBody3D
var visual_contact := Vector3.ZERO
const CLASH_DURATION := 0.21
const MAX_LIFE := 5
var life := MAX_LIFE
var move_input := Vector2.ZERO
## Online copies follow the server, which also lands the body.
var replicated := false
const PITCH_MIN := -0.82
const PITCH_MAX := 1.1
var step_left := 0.0
signal dash_charge_changed(charge: float)
var step_wait := 0.0:
	set(value):
		if step_wait != value:
			step_wait = value
			if is_player:
				dash_charge_changed.emit(1.0-step_wait/STEP_COOLDOWN)
var step_direction := Vector3.ZERO
var cut_time := -1.0
var connected := false
const WALK_SPEED := 5.5
const STEP_SPEED := 8.0
const STEP_DURATION := 0.16
const STEP_COOLDOWN := 1.1
const GROUND_ACCEL := 55.0
const BRAKING := 70.0
const AIR_ACCEL := 10.0
const Motion = preload("res://scripts/characters/ground_motion.gd")
const Settings = preload("res://scripts/settings.gd")
var jump_buffer := 0.0
var coyote_time := 0.0
var airborne := false
const LIGHT_RANGE := 1.35
const HEAVY_RANGE := 1.20
const LIGHT_CONTACT := 0.15
const HEAVY_CONTACT := 0.26
const WINDUP := 0.11
const SWEEP := 2.0 * (LIGHT_CONTACT - WINDUP)
const RECOVERY := 0.24

var heavy := false
var queued_heavy := false
const MISS_DELAY := 0.10
enum Attack { NORMAL, THRUST, CROSS, RETREAT }
var attack := Attack.NORMAL
var step_input := Vector2.ZERO
var windup := WINDUP
var sweep := SWEEP
var feint_left := 0.0
var feint_weight := 0.0
const CUT_BUFFER := 0.09
var cut_queued := false
enum Cut { DIAGONAL, BACKHAND, LEVEL }
var cut_style: int = Cut.DIAGONAL
var next_cut: int = Cut.DIAGONAL
var viewmodel: Node3D
var contact_left := 0.0
var hurt_left := 0.0
var hurt_side := 0.0
var impact_audio: AudioStreamPlayer3D
var hurt_audio: AudioStreamPlayer3D
const Feedback = preload("res://scripts/prototypes/knife_step/combat_feedback.gd")
const CONTACT_DURATION := 0.115
const HURT_DURATION := 0.24
const BODY_REACH := 0.6
var landed_down := false
var rest_tilt := Quaternion.IDENTITY
static var guard_library: AnimationLibrary

class GuardPose extends "res://scripts/prototypes/knife_step/grip_pose.gd":
	var twist := 0.0
	var reach := 0.0
	var attack_target := Vector3.ZERO
	var attack_weight := 0.0

	func _process_modification() -> void:
		var rig := get_skeleton()
		var turn := -0.22 + twist
		var lean := -0.07 + reach * 0.16
		rotate_local(rig, spine, Vector3(lean, turn * 0.6, 0))
		rotate_local(rig, chest, Vector3(0, turn * 0.4, 0))
		rotate_local(rig, head, Vector3(-lean - 0.27, -turn, 0))
		var shoulder := rig.get_bone_global_pose(left_upper).origin
		var elbow := rig.get_bone_global_pose(left_lower).origin
		var wrist := rig.get_bone_global_pose(left_hand).origin
		var shoulder_local := actor.to_local(rig.to_global(shoulder))
		var goal := rig.to_local(actor.to_global(Vector3(-0.24, shoulder_local.y - 0.04, shoulder_local.z - 0.28 + reach * 0.10)))
		solve_arm(rig, left_upper, left_lower, left_hand, 1, shoulder, elbow, wrist, goal, shoulder.distance_to(elbow), elbow.distance_to(wrist))
		var right := actor.to_local(rig.to_global(rig.get_bone_global_pose(upper).origin))
		var guard := Vector3(0.29, right.y - 0.20, right.z - 0.29)
		var weapon := grip.get_parent() as Node3D
		var rest := weapon.to_local(actor.to_global(guard))
		actor.shoulder_body = right
		grip.position = rest.lerp(attack_target, attack_weight)
		super._process_modification()

func create_arm_pose() -> SkeletonModifier3D:
	var pose := GuardPose.new()
	pose.actor = self
	return pose

func _ready() -> void:
	super._ready()
	set_physics_process(false)
	floor_snap_length = 0.15
	floor_constant_speed = true
	if not is_player:
		impact_audio = AudioStreamPlayer3D.new()
		hurt_audio = AudioStreamPlayer3D.new()
		impact_audio.stream = Feedback.impact_stream(false)
		hurt_audio.stream = Feedback.impact_stream(true)
		for channel in [impact_audio, hurt_audio]:
			channel.position.y = 1.3
			channel.volume_db = -7
			channel.unit_size = 2.0
			add_child(channel)
	if is_player:
		camera.near = 0.012

func wear(look: Resource) -> void:
	super.wear(look)
	if guard_library == null:
		var model := preload("res://assets/characters/animation_rig.scn").instantiate()
		var animator: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
		var guard := animator.get_animation("Sword Idle").duplicate() as Animation
		guard.loop_mode = Animation.LOOP_LINEAR
		guard_library = AnimationLibrary.new()
		guard_library.add_animation("Guard", guard)
		model.free()
	character.animator.add_animation_library("Knife", guard_library)
	if is_player:
		arm_pose.hide_head = false
		for model in [character.visual, weapon]:
			for mesh in model.find_children("*", "GeometryInstance3D", true, false):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		if viewmodel != null:
			viewmodel.free()
		viewmodel = preload("res://scripts/prototypes/knife_step/knife_viewmodel.gd").new()
		viewmodel.appearance = appearance
		camera.add_child(viewmodel)

func request_jump() -> void:
	if life > 0:
		jump_buffer = 0.12

func request_step(move: Vector2) -> bool:
	if life <= 0 or clash_left > 0 or step_wait > 0 or cut_time >= windup or move.is_zero_approx():
		return false
	begin_step(move)
	return true

func begin_step(move: Vector2) -> void:
	if cut_time >= 0:
		feint_weight = smoothstep(0, windup, cut_time)
		feint_left = 0.09
		cut_time = -1
		cut_queued = false
	step_input = move
	step_direction = (basis * Vector3(move.x, 0, move.y)).normalized()
	step_left = STEP_DURATION
	step_wait = STEP_COOLDOWN
	stepped.emit()

func contact_time() -> float:
	return HEAVY_CONTACT if heavy else LIGHT_CONTACT

func attack_range() -> float:
	return HEAVY_RANGE if heavy else LIGHT_RANGE

func missed() -> bool:
	return cut_time >= windup + sweep and !connected

func cut_end() -> float:
	var recovery := 0.44 if heavy else RECOVERY
	return windup + sweep + recovery + (MISS_DELAY if missed() else 0.0)

func behind(victim: CharacterBody3D) -> bool:
	var relative := global_position - victim.global_position
	relative.y = 0
	return relative.normalized().dot(victim.global_basis.z) >= 0.707107

func damage_against(victim: CharacterBody3D) -> int:
	return 1 + int(heavy) + int(behind(victim))

func request_cut(strong := false) -> void:
	if life <= 0 or clash_left > 0:
		return
	if cut_time >= cut_end() - CUT_BUFFER:
		if not cut_queued:
			queued_heavy = strong
		cut_queued = true
	elif cut_time < 0:
		if step_left <= 0:
			var style := next_cut
			next_cut = (style + 1) % Cut.size()
			begin_cut(strong, style, Attack.NORMAL)
		elif absf(step_input.x) >= absf(step_input.y):
			begin_cut(strong, Cut.BACKHAND if step_input.x < 0 else Cut.DIAGONAL, Attack.CROSS)
		else:
			begin_cut(strong, Cut.LEVEL, Attack.THRUST if step_input.y < 0 else Attack.RETREAT)

func begin_cut(strong: bool, style: int, kind: int) -> void:
	heavy = strong
	cut_style = style
	attack = kind as Attack
	feint_left = 0
	windup = 0.19 if heavy else WINDUP
	sweep = 2.0 * (contact_time() - windup)
	cut_time = 0
	connected = false
	cut_started.emit()

func advance(delta: float, move: Vector2, defer_contacts := false) -> void:
	impact_pending = false
	impact_target = null
	if life <= 0:
		return
	clash_left = maxf(0, clash_left - delta)
	near_left = maxf(0, near_left - delta)
	var direction := basis * Vector3(move.x, 0, move.y)
	var speed := WALK_SPEED
	if heavy and cut_time + delta >= windup and cut_time < windup + sweep:
		speed *= 0.85
	var grounded := is_on_floor()
	coyote_time = 0.10 if grounded else maxf(0, coyote_time - delta)
	var jumping := jump_buffer > 0 and coyote_time > 0
	jump_buffer = maxf(0, jump_buffer - delta)
	var desired := direction.limit_length() * speed
	var horizontal := Vector3(velocity.x, 0, velocity.z)
	if step_left > 0:
		horizontal = step_direction * STEP_SPEED
	elif grounded and not jumping:
		var acceleration := BRAKING if desired.is_zero_approx() else GROUND_ACCEL
		horizontal = horizontal.move_toward(desired, acceleration * delta)
	elif not desired.is_zero_approx():
		# Steer in the air without braking on release or losing dash momentum.
		var air_target := direction.limit_length() * maxf(speed, horizontal.length())
		horizontal = horizontal.move_toward(air_target, AIR_ACCEL * delta)
	if jumping:
		if step_left <= 0 and horizontal.length() < 3.0 and horizontal.dot(desired) > 0:
			horizontal = horizontal.move_toward(desired, 3.0 - horizontal.length())
		velocity.y = 7.0
		airborne = true
		jump_buffer = 0
		coyote_time = 0
	# Horizontal acceleration is already integrated, including diagonal input.
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	var falling := velocity.y < -2
	Motion.step(self, horizontal, delta, grounded, jumping)
	step_left = maxf(0, step_left - delta)
	step_wait = maxf(0, step_wait - delta)
	var travel := global_basis.inverse() * get_real_velocity()
	var planar := Vector2(travel.x, travel.z)
	var clip := "Knife/Guard"
	if planar.length_squared() > 0.04:
		if absf(travel.x) > absf(travel.z):
			clip = "Walk Right" if travel.x > 0 else "Walk Left"
		else:
			clip = "Walk Backward" if travel.z > 0 else "Walk Forward"
	var pace := 1.0 if clip == "Knife/Guard" else 1.3
	if jumping:
		character.play_clip("Jump Start", 3.6, 0.06)
	elif not is_on_floor():
		if character.current_clip != "Jump Start" or velocity.y <= 0:
			character.play_clip("Jump", 3.0, 0.09)
	elif airborne or (not grounded and falling):
		airborne = false
		character.play_clip("Jump Land", 3.0, 0.06)
	elif character.current_clip != "Jump Land" or not character.animator.is_playing() or planar.length() > 0.1:
		character.play_clip(clip, 1.65 if step_left > 0 else pace, 0.09)
	advance_pose(delta, minf(planar.length() / WALK_SPEED, 1.0))
	if not defer_contacts and impact_pending:
		select_contact()
		resolve_contact()

## Online copies only show the attack. The server moves the fighter and decides the hits.
func present(delta: float, moving: float) -> void:
	if life <= 0:
		return
	clash_left = maxf(0, clash_left - delta)
	near_left = maxf(0, near_left - delta)
	step_left = maxf(0, step_left - delta)
	step_wait = maxf(0, step_wait - delta)
	advance_pose(delta, moving)
	impact_pending = false

func advance_pose(delta: float, moving: float) -> void:
	contact_left = maxf(0, contact_left - delta)
	hurt_left = maxf(0, hurt_left - delta)
	update_impact()
	feint_left = maxf(0, feint_left - delta)
	var previous := cut_time
	if cut_time >= 0:
		cut_time += delta
		if previous < windup and cut_time >= windup:
			swung.emit()
		impact_pending = previous < contact_time() and cut_time >= contact_time()
		if cut_time >= cut_end():
			cut_time = -1
			if cut_queued:
				cut_queued = false
				request_cut(queued_heavy)
	update_cut_pose(delta, moving)

# Distances are measured between body axes. Posture and blade geometry are cosmetic.
func select_contact(preview := false) -> void:
	var forward := -global_basis.z
	var threshold := cos(deg_to_rad(24.0 if heavy else 42.0))
	var reach := attack_range()
	var nearest := INF
	var near_miss: CharacterBody3D
	var origin := global_position + Vector3.UP * 1.25
	for other in opponents:
		if other.life <= 0:
			continue
		var offset := other.global_position - global_position
		offset.y = 0
		var distance := offset.length()
		if distance > reach + 0.18 or distance >= nearest or forward.dot(offset.normalized()) < threshold:
			continue
		var height := origin.y + tan(weapon.rotation.x) * distance
		if height < other.global_position.y or height > other.global_position.y + 1.7:
			continue
		var point := other.global_position + Vector3.UP * clampf(height - other.global_position.y, 0.25, 1.5)
		var query := PhysicsRayQueryParameters3D.create(origin, point, 5, weapon.excluded)
		query.hit_from_inside = true
		if get_world_3d().direct_space_state.intersect_ray(query).get("collider") != other:
			continue
		nearest = distance
		visual_contact = point
		if distance <= reach or is_equal_approx(distance, reach):
			impact_target = other
		else:
			near_miss = other
	if preview:
		if impact_target != null:
			viewmodel.align_tip(visual_contact, 0.85 * smoothstep(windup - 0.035, contact_time(), cut_time))
		impact_target = null
	elif impact_target == null and near_miss != null:
		close_call.emit(near_miss, visual_contact)

func resolve_contact() -> void:
	impact_pending = false
	if life > 0 and impact_target != null and impact_target.life > 0:
		connected = true
		landed.emit(self, impact_target)
	impact_target = null

func rebound() -> void:
	clash_origin = arm_pose.attack_target
	clash_rotation = weapon.pivot.basis
	impact_pending = false
	impact_target = null
	cut_time = -1
	clash_left = CLASH_DURATION
	contact_left = CONTACT_DURATION
	step_left = 0

func dodge_feedback(point: Vector3) -> void:
	near_side = signf(to_local(point).x)
	if near_side == 0:
		near_side = 1
	near_left = 0.16
	update_impact()

func cut_side(progress: float) -> float:
	return lerpf(-1, 1, progress) if cut_style == Cut.BACKHAND else lerpf(1, -1, progress)

func update_cut_pose(delta: float, moving: float) -> void:
	var pose_time := contact_time() if impact_pending else cut_time
	var progress := smoothstep(windup, windup + sweep, pose_time)
	var recovery := clampf((cut_time - windup - sweep) / (cut_end() - windup - sweep), 0, 1)
	var weight := smoothstep(0, windup, cut_time) * (1.0 - smoothstep(0.06, 1, recovery))
	if feint_left > 0:
		weight = feint_weight * smoothstep(0, 0.09, feint_left)
	# Shoulder leads the wrist. The edge catches up at the middle of the sweep.
	var lead := sin(TAU * progress) * (0.105 if heavy else 0.065)
	var side := cut_side(progress + lead)
	var edge := cut_side(progress - lead)
	var extension := sin(progress * PI)
	var follow := sin(PI * smoothstep(0, 0.52, recovery))
	var tuck := sin(PI * recovery)
	var width := 0.34 if heavy else 0.26
	var height := side * 0.065 if cut_style != Cut.LEVEL else -0.035
	if attack == Attack.CROSS:
		width = 0.39
		height = 0.025 * side
	elif attack == Attack.RETREAT:
		width = 0.24
		height = -0.04 + progress * 0.10
	if heavy:
		height = lerpf(0.15, -0.085, progress) + 0.035 * extension
	var target := Vector3(0.11 + side * width, -0.235 + height, -0.45)
	target.z -= extension * (0.34 if heavy else 0.23)
	target.z += (0.045 if heavy else 0.025) * (1.0 - progress)
	if attack == Attack.RETREAT:
		target.z += 0.14 * progress
	var rotation_target := Vector3(-0.8 + height * 2.1 - extension * 0.43, -edge * 0.23, -edge * (1.13 if heavy else 0.89))
	rotation_target.z -= edge * follow * 0.19
	if attack == Attack.THRUST:
		side *= 0.16
		target = Vector3(0.19 - extension * 0.15, -0.29 + extension * 0.06, -0.32 - extension * 0.51)
		target.z += 0.09 if heavy else 0.0
		rotation_target = Vector3(-1.18 - extension * 0.36, 0.08, -0.32 + extension * 0.24)
	# Return below the cutting line so recovery reads differently from another hit.
	target.y -= tuck * (0.16 if heavy else 0.10)
	target.z += tuck * 0.075
	rotation_target.x -= tuck * 0.42
	arm_pose.twist = weight * (-side * (0.36 if heavy else 0.24) + extension * 0.21)
	arm_pose.reach = weight * (extension * (1.32 if heavy else 0.82) + follow * 0.22)
	var wrist := Basis.from_euler(rotation_target)
	if clash_left > 0:
		var recoil := smoothstep(0, 0.065, CLASH_DURATION - clash_left)
		weight = smoothstep(0, CLASH_DURATION - 0.065, clash_left)
		target = clash_origin.lerp(Vector3(0.36, -0.26, -0.29), recoil)
		wrist = clash_rotation.slerp(Basis.from_euler(Vector3(-0.42, 0.25, -0.62)), recoil)
	arm_pose.attack_weight = weight
	weapon.pivot.basis = Basis.from_euler(Vector3(-1.14, 0.12, -0.18)).slerp(wrist, weight)
	var shoulder := weapon.to_local(to_global(shoulder_body))
	arm_pose.attack_target = shoulder + (target - shoulder).limit_length(weapon.arm_reach)
	if viewmodel != null:
		var kick := contact_left / CONTACT_DURATION * (1.25 if heavy else 1.0)
		var roll := 0.11 if cut_style == Cut.BACKHAND else -0.11
		var settle := smoothstep(0, CONTACT_DURATION, contact_left) if clash_left <= 0 else 0.0
		viewmodel.update_pose(delta, weight, target, weapon.pivot.basis, step_left, moving, settle)
		if cut_time > windup - 0.035 and cut_time < contact_time():
			select_contact(true)
		if contact_left > 0:
			viewmodel.position.z += viewmodel.scale.z * 0.067 * kick * kick
			viewmodel.rotation.z = roll * kick * kick

func confirm_contact() -> void:
	contact_left = CONTACT_DURATION
	if viewmodel != null:
		# The first intersection can fall between two physics poses.
		viewmodel.align_tip(visual_contact)
	else:
		play_impact(hurt_audio)

func react_to_cut(source: CharacterBody3D) -> void:
	character.hit_received.emit(false)
	hurt_left = HURT_DURATION
	hurt_side = to_local(source.global_position).normalized().x
	if absf(hurt_side) < 0.2:
		hurt_side = 0.45 if source.cut_style == Cut.BACKHAND else -0.45
	if impact_audio != null:
		play_impact(impact_audio)
	update_impact()

func play_impact(channel: AudioStreamPlayer3D) -> void:
	channel.pitch_scale = randf_range(0.95, 1.05)
	channel.play()

func fall(source: CharacterBody3D) -> void:
	collision_layer = 0
	collision_mask = 1
	impact_pending = false
	impact_target = null
	arm_pose.active = false
	weapon.hide()
	if viewmodel != null:
		viewmodel.hide()
		for mesh in character.visual.find_children("*", "GeometryInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var forward := global_basis.z.dot(source.global_position - global_position) > 0
	character.play_clip("Traffic Fall Forward" if forward else "Traffic Fall Back", 0.72, 0.065)
	velocity = Vector3.DOWN
	landed_down = false
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	# An airborne knockout still lands on the level, even after combat stops.
	if not landed_down:
		if replicated:
			return
		velocity.y -= 22.0 * delta
		move_and_slide()
		if not is_on_floor():
			return
		land()
	# Lay the body along the slope while it drops.
	character.quaternion = character.quaternion.slerp(rest_tilt, 1.0 - exp(-11.0 * delta))
	if character.quaternion.angle_to(rest_tilt) < 0.005:
		character.quaternion = rest_tilt
		set_physics_process(false)

func land() -> void:
	landed_down = true
	rest_tilt = Quaternion(Vector3.UP, ground_normal())

func ground_normal() -> Vector3:
	# Average the floor under head and feet, ignoring walls and ledges.
	var slope := Vector2.ZERO
	for axis in 2:
		var direction := global_basis.x if axis == 0 else global_basis.z
		var count := 0
		for side: float in [-1.0, 1.0]:
			var point := global_position + direction * side * BODY_REACH
			var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.6, point + Vector3.DOWN * 0.6, 1)
			var ground := get_world_3d().direct_space_state.intersect_ray(query)
			if not ground.is_empty() and ground.normal.y > 0.7:
				slope[axis] += side * (ground.position.y - global_position.y) / BODY_REACH
				count += 1
		slope[axis] /= maxi(1, count)
	return Vector3(-slope.x, 1, -slope.y).normalized()

func update_impact() -> void:
	var remaining := hurt_left / HURT_DURATION
	var recoil := remaining * remaining
	var flinch := recoil * smoothstep(0.0, 0.045, HURT_DURATION - hurt_left)
	character.visual.rotation.x = 0.19 * flinch
	var dodge := near_side * sin(PI * near_left / 0.16)
	character.visual.rotation.z = -hurt_side * 0.12 * flinch - dodge * 0.055
	if is_player:
		var pulse := recoil * cos((1.0 - remaining) * TAU)
		camera.v_offset = -0.055 * pulse
		camera.h_offset = -hurt_side * 0.045 * pulse
		camera.rotation.z = hurt_side * 0.065 * pulse + dodge * 0.018

func look(relative: Vector2) -> void:
	var turn := relative * look_sensitivity * Settings.mouse_speed
	aim(rotation.y - turn.x, camera.rotation.x - turn.y)

func aim(yaw: float, pitch: float) -> void:
	rotation.y = yaw
	camera.rotation.x = clampf(pitch, PITCH_MIN, PITCH_MAX)
	weapon.rotation.x = camera.rotation.x

func restart(at: Vector3, yaw: float) -> void:
	set_physics_process(false)
	collision_layer = 4
	collision_mask = 5
	arm_pose.active = true
	weapon.show()
	if viewmodel != null and not viewmodel.visible:
		viewmodel.show()
		for mesh in character.visual.find_children("*", "GeometryInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	velocity = Vector3.ZERO
	move_input = Vector2.ZERO
	airborne = false
	jump_buffer = 0
	coyote_time = 0
	position = at
	rotation.y = yaw
	character.quaternion = Quaternion.IDENTITY
	camera.rotation.x = 0
	camera.position.z = -0.16
	camera.v_offset = 0
	weapon.rotation.x = 0
	life = MAX_LIFE
	heavy = false
	queued_heavy = false
	near_left = 0
	clash_left = 0
	impact_pending = false
	impact_target = null
	hurt_left = 0
	contact_left = 0
	if impact_audio != null:
		impact_audio.stop()
		hurt_audio.stop()
	update_impact()
	cut_queued = false
	feint_left = 0
	attack = Attack.NORMAL
	next_cut = Cut.DIAGONAL
	step_left = 0
	step_wait = 0
	cut_time = -1
	character.play_clip("Knife/Guard", 1.0, 0.0)
	update_cut_pose(0, 0)
