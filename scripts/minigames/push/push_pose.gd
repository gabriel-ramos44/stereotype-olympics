extends SkeletonModifier3D
## Per-instance upper-body overlay evaluated after the shared locomotion clips.
## Pushes preserve the gait; knockdowns use authored fall/get-up clips instead.

var actor: CharacterBody3D
var target: WeakRef
var direction := Vector3.FORWARD
var impact_direction := Vector3.ZERO
var chest := -1
var spine := -1
var upper := -1
var lower := -1
var hand := -1
var left_upper := -1
var left_lower := -1
var left_hand := -1
var right_index := -1
var left_index := -1
var head := -1
var hips := -1
var fall_yaw := 0.0
var crash_fall := false
var crash_elapsed := 0.0
var fingers: Array[int] = []
var open_fingers: Array[Quaternion] = []
var last_weight := 0.0
var last_reach := 0.0
var last_goal := Vector3.ZERO

func _ready() -> void:
	var rig := get_skeleton()
	spine = rig.find_bone("Spine")
	chest = rig.find_bone("Spine2")
	upper = rig.find_bone("RightArm")
	lower = rig.find_bone("RightForeArm")
	hand = rig.find_bone("RightHand")
	left_upper = rig.find_bone("LeftArm")
	left_lower = rig.find_bone("LeftForeArm")
	left_hand = rig.find_bone("LeftHand")
	right_index = rig.find_bone("RightHandIndex1")
	left_index = rig.find_bone("LeftHandIndex1")
	head = rig.find_bone("Head")
	hips = rig.find_bone("Hips")
	for name in ["RightHandIndex1", "RightHandIndex2", "RightHandIndex3", "RightHandThumb1", "RightHandThumb2", "LeftHandIndex1", "LeftHandIndex2", "LeftHandIndex3", "LeftHandThumb1", "LeftHandThumb2"]:
		var bone := rig.find_bone(name)
		if bone >= 0:
			fingers.append(bone)
			open_fingers.append(rig.get_bone_rest(bone).basis.get_rotation_quaternion())

func begin_push(value: Vector3) -> void:
	direction = value
	target = null

func set_target(value: CharacterBody3D) -> void:
	target = weakref(value) if value != null else null

func react(value: Vector3) -> void:
	impact_direction = value
	target = null

func begin_fall(value: Vector3, forward_clip: bool) -> void:
	# Authored clips fall along model +Z (prone) or -Z (supine).
	# Align their actual fall axis with the world impulse, including side impacts.
	var authored: Vector3 = actor.visual.global_basis * (Vector3.BACK if forward_clip else Vector3.FORWARD)
	fall_yaw = wrapf(atan2(value.x, value.z) - atan2(authored.x, authored.z), -PI, PI)

func end_fall() -> void:
	fall_yaw = 0.0
	crash_fall = false
	crash_elapsed = 0.0

func clear() -> void:
	target = null
	last_weight = 0.0
	last_reach = 0.0
	impact_direction = Vector3.ZERO
	fall_yaw = 0.0
	crash_fall = false
	crash_elapsed = 0.0

func _process_modification() -> void:
	var rig := get_skeleton()
	if rig == null or not is_instance_valid(actor):
		return
	last_weight = 0.0
	last_reach = 0.0
	if actor.knockdown_time > 0 or crash_fall:
		var elapsed: float = crash_elapsed if crash_fall else actor.knockdown_pose_time()
		var weight := smoothstep(0.0, 0.18, elapsed)
		if not crash_fall:
			weight *= 1.0 - smoothstep(0.66, actor.KNOCKDOWN_DURATION, elapsed)
		var hip_pose := rig.get_bone_global_pose(hips)
		var world_turn := Basis(Vector3.UP, fall_yaw * weight)
		set_bone_basis(rig, hips, rig.global_basis.inverse() * world_turn * rig.global_basis * hip_pose.basis)
		return
	# A short directional flinch layered on top of the current running gait.
	if actor.stagger_time > 0:
		var progress: float = 1.0 - actor.stagger_time / actor.STAGGER
		var weight := sin(PI * progress)
		var local: Vector3 = actor.visual.global_basis.inverse() * impact_direction
		rotate_local(rig, spine, Vector3(local.z * 0.10, 0, -local.x * 0.10) * weight)
		rotate_local(rig, chest, Vector3(local.z * 0.08, 0, -local.x * 0.08) * weight)
		return
	if actor.grab.is_held():
		rotate_local(rig, spine, Vector3(0.06, 0, 0))
	var grab_weight: float = actor.grab.pose_weight()
	if actor.action_time <= 0 and grab_weight <= 0:
		return
	var elapsed: float = actor.push_windup + actor.push_recovery - actor.action_time
	var weight: float
	if elapsed < actor.push_windup:
		weight = smoothstep(0.0, actor.push_windup, elapsed)
	else:
		weight = 1.0 - smoothstep(0.0, actor.push_recovery, elapsed - actor.push_windup)
	if grab_weight > 0:
		weight = grab_weight
		direction = actor.grab.direction
		target = actor.grab.visual_target
	last_weight = weight
	var local_direction: Vector3 = actor.visual.global_basis.inverse() * direction
	var twist := clampf(atan2(local_direction.x, local_direction.z), -0.35, 0.35)
	rotate_local(rig, spine, Vector3(0.25 if grab_weight > 0 else 0.15, twist * 0.3, 0) * weight)
	rotate_local(rig, chest, Vector3(0.12, twist * 0.4, 0) * weight)
	if grab_weight > 0:
		# Remove the gait's shoulder yaw before reaching with both hands.
		var right := rig.to_global(rig.get_bone_global_pose(upper).origin)
		var left := rig.to_global(rig.get_bone_global_pose(left_upper).origin)
		var shoulder_axis := right - left
		var desired_axis := direction.cross(Vector3.UP)
		var correction := wrapf(atan2(desired_axis.x, desired_axis.z) - atan2(shoulder_axis.x, shoulder_axis.z), -PI, PI)
		var spine_pose := rig.get_bone_global_pose(spine)
		set_bone_basis(rig, spine, rig.global_basis.inverse() * Basis(Vector3.UP, clampf(correction, -0.45, 0.45) * weight) * rig.global_basis * spine_pose.basis)
		var added_lean := fit_grab_reach(rig, weight)
		# Keep the large cartoon head upright while the torso reaches forward.
		rotate_local(rig, head, Vector3(-(0.25 * weight + added_lean) * 0.85, 0, 0))
	apply_arm(rig, upper, lower, hand, -1.0, weight)
	apply_arm(rig, left_upper, left_lower, left_hand, 1.0, weight)
	for i in fingers.size():
		var bone := fingers[i]
		var rotation := open_fingers[i]
		if grab_weight > 0:
			rotation *= Quaternion(Vector3.RIGHT, 0.45)
		rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone).slerp(rotation, weight))

func apply_arm(rig: Skeleton3D, upper: int, lower: int, hand: int, side: float, weight: float) -> void:
	var shoulder := rig.get_bone_global_pose(upper).origin
	var wrist := rig.get_bone_global_pose(hand).origin
	var elbow := rig.get_bone_global_pose(lower).origin
	var upper_length := shoulder.distance_to(elbow)
	var lower_length := elbow.distance_to(wrist)
	# Misses extend into free space; target tracking only adjusts the visual gesture.
	var goal_world := actor.global_position + Vector3.UP * (0.83 if actor.crouching else 1.16) + direction * 0.65
	var candidate: Object = target.get_ref() if target != null else null
	if is_instance_valid(candidate):
		# Aim at the near side of the torso, never through its centre.
		goal_world = candidate.global_position + Vector3.UP * (0.8 if candidate.crouching else 1.16) - direction * 0.28
	# Two separate contact points, shoulder-width apart, on the same torso.
	goal_world += actor.visual.global_basis.x * side * 0.16
	var goal := rig.to_local(goal_world)
	var offset := goal - shoulder
	# Targets may leave the cone during windup; never twist the arm behind the back.
	offset.x = clampf(offset.x, -0.45 / 0.48, 0.45 / 0.48)
	offset.y = clampf(offset.y, -0.3 / 0.48, 0.2 / 0.48)
	offset.z = maxf(offset.z, 0.18 / 0.48)
	var reach := minf(offset.length(), (upper_length + lower_length) * 0.96)
	goal = shoulder + offset.normalized() * reach
	# Reach toward the contact on the way out, then blend back to the live gait.
	var solved_upper := rig.get_bone_pose_rotation(upper)
	var solved_lower := rig.get_bone_pose_rotation(lower)
	var solved_hand := rig.get_bone_pose_rotation(hand)
	if is_instance_valid(candidate) and actor.grab.pose_weight() > 0:
		# Solve the palm centre onto the torso; a wrist-only target leaves a gap.
		goal_world = actor.grab.contact_point(candidate, side)
		set_bone_basis(rig, hand, Basis(Vector3.UP, PI if side < 0 else 0.0))
		var index := right_index if side < 0 else left_index
		var palm_offset := rig.get_bone_global_pose(hand).basis * rig.get_bone_pose(index).origin * 0.5
		goal = rig.to_local(goal_world) - palm_offset
		offset = goal - shoulder
		reach = minf(offset.length(), (upper_length + lower_length) * 0.98)
		goal = shoulder + offset.normalized() * reach
	solve_arm(rig, upper, lower, hand, side, shoulder, elbow, wrist, goal, upper_length, lower_length)
	# Keep an open pushing palm aligned with the model's forward-facing rig.
	set_bone_basis(rig, hand, Basis(Vector3.UP, PI if side < 0 else 0.0))
	rig.set_bone_pose_rotation(upper, solved_upper.slerp(rig.get_bone_pose_rotation(upper), weight))
	rig.set_bone_pose_rotation(lower, solved_lower.slerp(rig.get_bone_pose_rotation(lower), weight))
	rig.set_bone_pose_rotation(hand, solved_hand.slerp(rig.get_bone_pose_rotation(hand), weight))
	last_reach = maxf(last_reach, reach * rig.global_basis.get_scale().x)
	last_goal = rig.to_global(goal)

func fit_grab_reach(rig: Skeleton3D, weight: float) -> float:
	var candidate: Object = target.get_ref() if target != null else null
	if not is_instance_valid(candidate):
		return 0.0
	var remaining := 0.35 * weight
	var total := 0.0
	# Two bounded torso adjustments absorb gait/shoulder variation, not bone length.
	for iteration in 2:
		var correction := 0.0
		for side in [-1.0, 1.0]:
			var arm := upper if side < 0 else left_upper
			var forearm := lower if side < 0 else left_lower
			var wrist := hand if side < 0 else left_hand
			var index := right_index if side < 0 else left_index
			var shoulder := rig.to_global(rig.get_bone_global_pose(arm).origin)
			var elbow := rig.to_global(rig.get_bone_global_pose(forearm).origin)
			var palm_base := rig.to_global(rig.get_bone_global_pose(wrist).origin)
			var length := shoulder.distance_to(elbow) + elbow.distance_to(palm_base)
			var palm_offset := rig.global_basis * Basis(Vector3.UP, PI if side < 0 else 0.0) * rig.get_bone_pose(index).origin * 0.5
			var goal: Vector3 = actor.grab.contact_point(candidate, side) - palm_offset
			var lever := maxf(0.2, shoulder.y - rig.to_global(rig.get_bone_global_pose(spine).origin).y)
			correction = maxf(correction, (shoulder.distance_to(goal) - length * 0.94) / lever)
		correction = clampf(correction * weight, 0, remaining)
		rotate_local(rig, spine, Vector3(correction, 0, 0))
		remaining -= correction
		total += correction
	return total

func rotate_local(rig: Skeleton3D, bone: int, angles: Vector3) -> void:
	if bone >= 0:
		rig.set_bone_pose_rotation(bone, rig.get_bone_pose_rotation(bone) * Quaternion.from_euler(angles))

func solve_arm(rig: Skeleton3D, upper: int, lower: int, hand: int, side: float, shoulder: Vector3, elbow: Vector3, wrist: Vector3, goal: Vector3, upper_length: float, lower_length: float) -> void:
	var offset := goal - shoulder
	var axis := offset.normalized()
	var reach := clampf(offset.length(), absf(upper_length - lower_length) + 0.001, (upper_length + lower_length) * 0.98)
	var cosine := clampf((upper_length * upper_length + reach * reach - lower_length * lower_length) / (2.0 * upper_length * reach), -1.0, 1.0)
	# Right elbow bends outward/downward, including when the target moves sideways.
	var bend := Vector3(side * 0.7, -1.0, 0)
	bend = (bend - axis * bend.dot(axis)).normalized()
	var desired_elbow := shoulder + axis * upper_length * cosine + bend * upper_length * sqrt(1.0 - cosine * cosine)
	set_bone_basis(rig, upper, Basis(Quaternion((elbow - shoulder).normalized(), (desired_elbow - shoulder).normalized())) * rig.get_bone_global_pose(upper).basis)
	elbow = rig.get_bone_global_pose(lower).origin
	wrist = rig.get_bone_global_pose(hand).origin
	set_bone_basis(rig, lower, Basis(Quaternion((wrist - elbow).normalized(), (goal - elbow).normalized())) * rig.get_bone_global_pose(lower).basis)

func set_bone_basis(rig: Skeleton3D, bone: int, basis: Basis) -> void:
	var parent := rig.get_bone_parent(bone)
	var parent_basis := rig.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	rig.set_bone_pose_rotation(bone, (parent_basis.inverse() * basis).orthonormalized().get_rotation_quaternion())


