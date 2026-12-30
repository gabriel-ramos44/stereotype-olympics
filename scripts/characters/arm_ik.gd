extends RefCounted
## Two-bone solve in skeleton space. Call while authoring animation keys.
static func solve_arm(skeleton: Skeleton3D, side: String, wrist: Vector3, preferred_elbow: Vector3, reach_ratio := 0.98) -> void:
	var upper := skeleton.find_bone(side + "Arm")
	var lower := skeleton.find_bone(side + "ForeArm")
	var hand := skeleton.find_bone(side + "Hand")
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var elbow := skeleton.get_bone_global_pose(lower).origin
	var current_wrist := skeleton.get_bone_global_pose(hand).origin
	var upper_length := shoulder.distance_to(elbow)
	var lower_length := elbow.distance_to(current_wrist)
	var direction := (wrist - shoulder).normalized()
	var reach := clampf(shoulder.distance_to(wrist), absf(upper_length - lower_length) + 0.001, (upper_length + lower_length) * reach_ratio)
	var cosine := clampf((upper_length * upper_length + reach * reach - lower_length * lower_length) / (2.0 * upper_length * reach), -1.0, 1.0)
	var bend := preferred_elbow - shoulder
	bend = (bend - direction * bend.dot(direction)).normalized()
	var target_elbow := shoulder + direction * upper_length * cosine + bend * upper_length * sqrt(1.0 - cosine * cosine)
	var pose := skeleton.get_bone_global_pose(upper)
	set_global_basis(skeleton, upper, Basis(Quaternion((elbow - shoulder).normalized(), (target_elbow - shoulder).normalized())) * pose.basis)
	elbow = skeleton.get_bone_global_pose(lower).origin
	current_wrist = skeleton.get_bone_global_pose(hand).origin
	pose = skeleton.get_bone_global_pose(lower)
	set_global_basis(skeleton, lower, Basis(Quaternion((current_wrist - elbow).normalized(), (wrist - elbow).normalized())) * pose.basis)

static func set_global_basis(skeleton: Skeleton3D, bone: int, basis: Basis) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var parent_basis := skeleton.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	var local := parent_basis.inverse() * basis
	skeleton.set_bone_pose_rotation(bone, local.orthonormalized().get_rotation_quaternion())


## Overlay only the corrected rotations on a private duplicate of the source.
static func apply_tracks(clip: Animation, correction: Animation) -> void:
	assert(is_equal_approx(clip.length,correction.length))
	for track in correction.get_track_count():
		var original := clip.find_track(correction.track_get_path(track),Animation.TYPE_ROTATION_3D)
		assert(original >= 0)
		clip.remove_track(original)
		correction.copy_track(track,clip)
