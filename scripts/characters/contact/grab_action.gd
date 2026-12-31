extends Node
## Per-participant short hold. Arena resolves contact; actors retain their physics.
const WINDUP := 0.18
const MAX_HOLD := 1.8
const COOLDOWN := 3.0
const PROTECTION := 1.1
const REACH := 0.78
const BREAK_DISTANCE := 1.05
const STRAIN_GRACE := 0.12
const FADE := 0.16

signal contact_requested(source: CharacterBody3D, direction: Vector3)
signal hold_started(target: CharacterBody3D)
signal hold_ended(target: CharacterBody3D)

var actor: CharacterBody3D
var arena: Node3D
var target: CharacterBody3D
var holder: CharacterBody3D
var visual_target: WeakRef
var direction := Vector3.FORWARD
var windup_time := -1.0
var hold_time := 0.0
var cooldown := 0.0
var protection := 0.0
var fade_time := 0.0
var fade_weight := 0.0
var strain_time := 0.0
var assisted := false
var windup_duration := WINDUP
var cooldown_duration := COOLDOWN
var attempt_time := 0.0
var approach_start := Vector3.ZERO
var drive_velocity := Vector3.ZERO

func is_holding() -> bool:
	return is_instance_valid(target)

func is_held() -> bool:
	return is_instance_valid(holder)

func busy() -> bool:
	return windup_time >= 0 or is_holding() or is_held()

func pose_weight() -> float:
	if is_holding():
		return 1.0
	if windup_time >= 0:
		return smoothstep(0.0, windup_duration, windup_duration - windup_time)
	return fade_weight * smoothstep(0.0, FADE, fade_time)

func request() -> bool:
	if not actor.active or not is_instance_valid(arena) or not arena.running or busy() or cooldown > 0:
		return false
	if actor.action_time > 0 or actor.stagger_time > 0 or actor.knockdown_time > 0 or not actor.is_on_floor() or actor.crouching:
		return false
	direction = Basis(Vector3.UP, actor.view_yaw) * Vector3.FORWARD
	var candidate: CharacterBody3D = arena.find_grab_target(actor, direction)
	if assisted and candidate == null:
		cooldown = 0.10
		return false
	cooldown = cooldown_duration
	windup_time = windup_duration
	attempt_time = 0.30 if assisted else 0.0
	approach_start = actor.position
	fade_time = 0.0
	visual_target = weakref(candidate) if candidate != null else null
	if assisted:
		direction = (candidate.position - actor.position).normalized()
		actor.view_yaw = atan2(-direction.x, -direction.z)
	return true

func is_approaching() -> bool:
	return assisted and windup_time >= 0 and not is_holding() and not is_held()

func approach_motion(desired: Vector3) -> Vector3:
	var candidate: Object = visual_target.get_ref() if visual_target != null else null
	if not is_instance_valid(candidate) or actor.position.distance_to(approach_start) > 0.45 or not arena.has_sight(actor, candidate):
		return desired
	var offset: Vector3 = candidate.position - actor.position
	offset.y = 0
	direction = offset.normalized()
	actor.view_yaw = atan2(-direction.x, -direction.z)
	if offset.length() <= 0.75:
		return desired
	return desired - direction * desired.dot(direction) + direction * maxf(4.0, desired.dot(direction))

func can_be_held() -> bool:
	return actor.active and not busy() and protection <= 0 and actor.protection_time <= 0 and actor.knockdown_time <= 0 and actor.stagger_time <= 0 and actor.is_on_floor() and not actor.crouching

func attach(value: CharacterBody3D) -> bool:
	if not is_instance_valid(value) or value == actor or value.team_id == actor.team_id or not value.grab.can_be_held() or is_held() or is_holding():
		return false
	target = value
	target.grab.holder = actor
	visual_target = weakref(value)
	hold_time = MAX_HOLD
	strain_time = 0.0
	drive_velocity = Vector3.ZERO
	windup_time = -1.0
	# A grab interrupts a throw/push wind-up without causing a hit or a fall.
	target.action_time = 0.0
	target.release_time = -1.0
	target.jump_buffer = 0.0
	actor.jump_buffer = 0.0
	actor.focus_changed.emit(true)
	hold_started.emit(value)
	return true

func release() -> void:
	fade_weight = pose_weight()
	fade_time = FADE if fade_weight > 0 else 0.0
	windup_time = -1.0
	hold_time = 0.0
	strain_time = 0.0
	attempt_time = 0.0
	drive_velocity = Vector3.ZERO
	if is_holding():
		var previous := target
		target = null
		if previous.grab.holder == actor:
			previous.grab.holder = null
			previous.grab.protection = PROTECTION
		actor.focus_changed.emit(false)
		hold_ended.emit(previous)
	else:
		target = null

func interrupt() -> void:
	if is_held():
		var previous := holder
		holder = null
		previous.grab.release()
		protection = PROTECTION
	release()

func tick(delta: float) -> void:
	cooldown = maxf(0, cooldown - delta)
	protection = maxf(0, protection - delta)
	fade_time = maxf(0, fade_time - delta)
	if fade_time <= 0 and not busy():
		visual_target = null
	if windup_time >= 0:
		attempt_time = maxf(0, attempt_time - delta)
		windup_time -= delta
		if windup_time < 0:
			contact_requested.emit(actor, direction)
			if not is_holding():
				if assisted and attempt_time > 0:
					windup_time = 0.0
				else:
					fade_weight = 1.0
					fade_time = FADE
					if assisted:
						cooldown = minf(cooldown, 0.22)
	if is_holding():
		hold_time -= delta
		var offset: Vector3 = target.global_position - actor.global_position
		var strained: bool = not actor.is_on_floor() or not target.is_on_floor() or offset.length() > BREAK_DISTANCE or absf(offset.y) > 0.65
		strain_time = strain_time + delta if strained else 0.0
		if hold_time <= 0 or strain_time >= STRAIN_GRACE or not arena.has_sight(actor, target):
			release()
		else:
			direction = Vector3(offset.x, 0, offset.z).normalized()
	elif target != null:
		release()
	if holder != null and not is_instance_valid(holder):
		holder = null
		protection = PROTECTION

func resist_separation(movement: Vector3) -> Vector3:
	var partner: CharacterBody3D = target if is_holding() else holder
	if not is_instance_valid(partner):
		return movement
	var offset := actor.global_position - partner.global_position
	offset.y = 0
	var distance := offset.length()
	if distance < 0.01:
		return movement
	var outward := offset / distance
	var common := Vector3.ZERO
	if assisted:
		common = drive_velocity if is_holding() else holder.grab.drive_velocity
	var separating_speed := maxf(0, (movement - common).dot(outward))
	# Resist pulling apart, while preserving approach, lateral steering and gravity.
	return movement - outward * separating_speed * smoothstep(0.72, 0.78, distance)

func pulling_motion(desired: Vector3, delta: float) -> Vector3:
	if not assisted:
		return desired
	if is_holding():
		desired = desired.limit_length(2.4)
		drive_velocity = Vector3(move_toward(actor.velocity.x, desired.x, 22.0 * delta), 0, move_toward(actor.velocity.z, desired.z, 22.0 * delta))
	elif is_held():
		var offset: Vector3 = holder.position - actor.position
		offset.y = 0
		var correction := offset.normalized() * clampf((offset.length() - 0.74) * 16.0, -0.3, 0.8)
		desired = (holder.grab.drive_velocity + desired * 0.25 + correction).limit_length(3.5)
	return desired

func contact_point(partner: CharacterBody3D, side: float) -> Vector3:
	# Contact sits on the shared model's upper torso, not on its larger capsule.
	var rig: Skeleton3D = partner.push_pose.get_skeleton()
	var right := rig.to_global(rig.get_bone_global_pose(partner.push_pose.upper).origin)
	var left := rig.to_global(rig.get_bone_global_pose(partner.push_pose.left_upper).origin)
	var chest := (right + left) * 0.5
	var basis: Basis = partner.visual.global_basis.orthonormalized()
	var outward := basis.inverse() * (actor.global_position - partner.global_position)
	var angle := atan2(outward.x, outward.z) - side * 0.55
	return chest + basis * Vector3(sin(angle) * 0.20, -0.05, cos(angle) * 0.13)

func reset() -> void:
	interrupt()
	target = null
	holder = null
	visual_target = null
	windup_time = -1.0
	cooldown = 0.0
	protection = 0.0
	fade_time = 0.0
	fade_weight = 0.0

func _exit_tree() -> void:
	interrupt()
