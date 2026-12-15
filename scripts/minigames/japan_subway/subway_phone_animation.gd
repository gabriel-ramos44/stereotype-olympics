extends RefCounted
## Authors phone grips as ordinary animation keys at setup, never as runtime IK.
## All dimensions below are in character metres; the imported rig uses scale 0.48.

const MODEL_SCALE := 0.48
const MOUNT_OFFSET := Vector3(-0.10, 0.11, -0.01) / MODEL_SCALE
const ARM_BONES := ["RightArm", "RightForeArm", "RightHand", "LeftArm", "LeftForeArm", "LeftHand"]

static func build(animator: AnimationPlayer, skeleton: Skeleton3D, source_clip: String, extended := false, reading: Dictionary = {}) -> Animation:
	var source := animator.get_animation(source_clip)
	var result: Animation = source.duplicate()
	result.loop_mode = Animation.LOOP_LINEAR
	var bones: Array[int] = []
	var paths: Dictionary = {}
	for track in range(source.get_track_count()):
		var path := source.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var bone_name := String(path.get_subname(0))
		if bone_name in ARM_BONES or bone_name.begins_with("RightHand") or bone_name.begins_with("LeftHand") or (not reading.is_empty() and bone_name == "Head"):
			if source.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				var bone := skeleton.find_bone(bone_name)
				if bone >= 0 and not paths.has(bone):
					bones.append(bone)
					paths[bone] = path
	for track in range(result.get_track_count() - 1, -1, -1):
		if result.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			var path := result.track_get_path(track)
			if path.get_subname_count() > 0 and skeleton.find_bone(path.get_subname(0)) in bones:
				result.remove_track(track)
	var tracks: Dictionary = {}
	for bone in bones:
		var track := result.add_track(Animation.TYPE_ROTATION_3D)
		result.track_set_path(track, paths[bone])
		tracks[bone] = track
	# Sample the seated sway, then solve two arms around a vertical phone.
	# These solutions are saved as shared immutable keys, not applied during play.
	var sample_count := maxi(2, ceili(source.length * 10.0))
	var first_pose: Dictionary = {}
	for sample in range(sample_count + 1):
		var time := source.length * float(sample) / sample_count
		animator.play(source_clip, 0.0)
		animator.seek(minf(time, source.length - 0.001), true)
		animator.advance(0.0)
		var shoulder_center := (position(skeleton, "RightArm") + position(skeleton, "LeftArm")) * 0.5
		var phone_basis := Basis(Vector3.RIGHT, reading.get("tilt", 0.0))
		for side in ["Right", "Left"]:
			var sign_side := -1.0 if side == "Right" else 1.0
			# Photographers reach out, with a slight elbow bend; the passenger reads closer.
			var wrist_offset := Vector3(sign_side * 0.10, -0.08, 0.43) if extended else Vector3(sign_side * 0.10, -0.12, 0.29)
			var elbow_offset := Vector3(sign_side * 0.22, -0.16, 0.18) if extended else Vector3(sign_side * 0.25, -0.23, 0.04)
			if extended and side == "Left":
				# Cradle the lower corner, leaving the camera and shutter hand clear.
				wrist_offset += Vector3(-0.014, -0.034, -0.014)
			if not reading.is_empty():
				wrist_offset = reading["wrist"] + Vector3(sign_side * 0.10, 0, 0)
				elbow_offset = Vector3(sign_side * 0.24, -0.23, 0.12)
			var wrist := shoulder_center + wrist_offset / MODEL_SCALE
			var elbow := shoulder_center + elbow_offset / MODEL_SCALE
			solve_arm(skeleton, side, wrist, elbow)
			# Fingers run up the two edges; thumbs face the screen from each side.
			var grip_yaw := PI if side == "Right" else 0.0
			if extended and side == "Left":
				# The support palm faces the phone's side, so its fingers wrap
				# inward rather than pointing out in front of the camera.
				grip_yaw = deg_to_rad(-70.0)
			set_global_basis(skeleton, skeleton.find_bone(side + "Hand"), phone_basis * Basis(Vector3.UP, grip_yaw))
		if not reading.is_empty():
			var hand_pose := skeleton.get_bone_global_pose(skeleton.find_bone("RightHand"))
			var screen := hand_pose * MOUNT_OFFSET
			var head := skeleton.find_bone("Head")
			var eyes := skeleton.get_bone_global_pose(head).origin + Vector3.UP * (0.10 / MODEL_SCALE)
			var toward_screen := screen - eyes
			var pitch := clampf(atan2(-toward_screen.y, Vector2(toward_screen.x, toward_screen.z).length()), 0.12, 0.95)
			var yaw := clampf(atan2(toward_screen.x, toward_screen.z), -0.3, 0.3)
			set_global_basis(skeleton, head, Basis.from_euler(Vector3(pitch, yaw, 0)))
		for bone in bones:
			var name := skeleton.get_bone_name(bone)
			var rest_rotation := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
			if name.contains("Index"):
				var curl := 0.22 if name.ends_with("1") else 0.65
				skeleton.set_bone_pose_rotation(bone, rest_rotation * Quaternion(Vector3.RIGHT, curl))
			elif name.contains("Thumb"):
				skeleton.set_bone_pose_rotation(bone, rest_rotation * Quaternion(Vector3.RIGHT, 0.18))
			var rotation := skeleton.get_bone_pose_rotation(bone)
			if sample == 0:
				first_pose[bone] = rotation
			if sample == sample_count:
				rotation = first_pose[bone]
			result.rotation_track_insert_key(tracks[bone], time, rotation)
	animator.stop()
	return result

static func position(skeleton: Skeleton3D, bone_name: String) -> Vector3:
	return skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin

static func transition(animator: AnimationPlayer, skeleton: Skeleton3D, source_clip: String, hold: Animation, raising: bool) -> Animation:
	var source := animator.get_animation(source_clip)
	var result: Animation = source.duplicate()
	result.length = 0.22 if raising else 0.18
	result.loop_mode = Animation.LOOP_NONE
	animator.play(source_clip, 0.0)
	animator.seek(0.0, true)
	animator.advance(0.0)
	for track in range(hold.get_track_count()):
		if hold.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var path := hold.track_get_path(track)
		var name := String(path.get_subname(0)) if path.get_subname_count() > 0 else ""
		if name not in ARM_BONES and not name.begins_with("RightHand") and not name.begins_with("LeftHand"):
			continue
		var existing := result.find_track(path, Animation.TYPE_ROTATION_3D)
		if existing >= 0:
			result.remove_track(existing)
		var next := result.add_track(Animation.TYPE_ROTATION_3D)
		result.track_set_path(next, path)
		var idle_rotation := skeleton.get_bone_pose_rotation(skeleton.find_bone(name))
		var hold_rotation := hold.rotation_track_interpolate(track, 0.0)
		var first := idle_rotation if raising else hold_rotation
		var last := hold_rotation if raising else idle_rotation
		result.rotation_track_insert_key(next, 0.0, first)
		result.rotation_track_insert_key(next, result.length * 0.5, first.slerp(last, 0.5))
		result.rotation_track_insert_key(next, result.length, last)
	animator.stop()
	return result

static func solve_arm(skeleton: Skeleton3D, side: String, wrist: Vector3, preferred_elbow: Vector3) -> void:
	var upper := skeleton.find_bone(side + "Arm")
	var lower := skeleton.find_bone(side + "ForeArm")
	var hand := skeleton.find_bone(side + "Hand")
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var elbow := skeleton.get_bone_global_pose(lower).origin
	var current_wrist := skeleton.get_bone_global_pose(hand).origin
	var upper_length := shoulder.distance_to(elbow)
	var lower_length := elbow.distance_to(current_wrist)
	var direction := (wrist - shoulder).normalized()
	var reach := clampf(shoulder.distance_to(wrist), absf(upper_length - lower_length) + 0.001, (upper_length + lower_length) * 0.98)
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
