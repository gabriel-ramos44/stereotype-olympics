extends "res://scripts/characters/arm_ik.gd"
## Authors phone grips as ordinary animation keys at setup, never as runtime IK.
## All dimensions below are in character metres; the imported rig uses scale 0.48.

# Fraction of the raise at which both wrists have reached the lower grip.
const GRIP_START := 0.46
const MODEL_SCALE := 0.48
const GRIP_YAW := PI + 2.25
const GRIP_ROLL := 0.055
const ARM_BONES := ["RightArm", "RightForeArm", "RightHand", "LeftArm", "LeftForeArm", "LeftHand"]

const BASE_YAW := GRIP_YAW - 0.83
const BASE_ROLL := 0.16

static func phone_mount(modular := false) -> Transform3D:
	# Counter the wrist roll so the screen stays vertical.
	var mount := Basis(Vector3.UP, -BASE_YAW if modular else -GRIP_YAW) * Basis(Vector3.BACK, BASE_ROLL if modular else GRIP_ROLL)
	return Transform3D(mount, mount * (Vector3(0.10, 0.132 if modular else 0.145, 0.015 if modular else -0.015) / MODEL_SCALE))

static func build(animator: AnimationPlayer, skeleton: Skeleton3D, source_clip: String, extended := false, reading: Dictionary = {}, modular := false) -> Animation:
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
		if bone_name in ARM_BONES or bone_name.begins_with("RightHand") or bone_name.begins_with("LeftHand") or ((extended or not reading.is_empty()) and bone_name == "Head"):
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
		# Keep both wrists within reach when a seated clip turns one shoulder back.
		var reach_adjust := 0.0
		if modular and extended:
			var depth := position(skeleton,"RightArm").z - position(skeleton,"LeftArm").z
			reach_adjust = maxf(0.0, absf(depth)*MODEL_SCALE - 0.04)*0.5
		var phone_basis := Basis(Vector3.RIGHT, reading.get("tilt", 0.0))
		for side in ["Right", "Left"]:
			var sign_side := -1.0 if side == "Right" else 1.0
			# Photographers reach out, with a slight elbow bend; the passenger reads closer.
			var wrist_offset := Vector3(sign_side * 0.10, -0.08, 0.43) if extended else Vector3(sign_side * 0.10, -0.12, 0.37)
			var elbow_offset := Vector3(sign_side * 0.22, -0.16, 0.18) if extended else Vector3(sign_side * 0.25, -0.23, 0.04)
			if extended and side == "Left":
				# Cradle the lower corner, leaving the camera and shutter hand clear.
				wrist_offset += Vector3(-0.014, -0.014, -0.006)
			if not reading.is_empty():
				wrist_offset = reading["wrist"] + Vector3(sign_side * 0.10, 0, 0)
				elbow_offset = Vector3(sign_side * 0.24, -0.23, 0.12)
			if modular:
				wrist_offset.y -= 0.04
				wrist_offset.z -= reach_adjust
			var wrist := shoulder_center + wrist_offset / MODEL_SCALE
			var elbow := shoulder_center + elbow_offset / MODEL_SCALE
			solve_arm(skeleton, side, wrist, elbow)
			# Fingers run up the two edges; thumbs face the screen from each side.
			var yaw_offset := BASE_YAW if modular else GRIP_YAW
			var grip_yaw := yaw_offset if side == "Right" else PI - yaw_offset
			var grip := Basis(Vector3.BACK, sign_side * (BASE_ROLL if modular else GRIP_ROLL)) * Basis(Vector3.UP, grip_yaw)
			set_global_basis(skeleton, skeleton.find_bone(side + "Hand"), phone_basis * grip)
		if extended or not reading.is_empty():
			var hand_pose := skeleton.get_bone_global_pose(skeleton.find_bone("RightHand"))
			var screen := hand_pose * phone_mount(modular).origin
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
				var curl := 0.10 if name.ends_with("1") else 0.18
				skeleton.set_bone_pose_rotation(bone, rest_rotation * Quaternion(Vector3.RIGHT, -curl if name.begins_with("Left") else curl))
			elif name.contains("Thumb"):
				var thumb := Quaternion(Vector3.RIGHT, 0.18)
				if modular and name.ends_with("1"):
					thumb = Quaternion(Vector3.BACK, 0.39) * Quaternion(Vector3.RIGHT, -0.20 if name.begins_with("Right") else 0.21)
				elif modular:
					thumb = Quaternion(Vector3.BACK, 0.28 if name.ends_with("2") else 0.12)
				skeleton.set_bone_pose_rotation(bone, rest_rotation * thumb)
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
		if name != "Head" and name not in ARM_BONES and not name.begins_with("RightHand") and not name.begins_with("LeftHand"):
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
		if source_clip != "Idle":
			# Rotate both arms around the same horizontal axis. The grip travels
			# as a pair from the lap to the camera position.
			var low := hold_rotation
			if name in ["RightArm", "LeftArm"]:
				var parent := skeleton.get_bone_parent(skeleton.find_bone(name))
				var axes := skeleton.get_bone_global_pose(parent).basis.orthonormalized()
				low = Quaternion(axes.inverse() * Vector3.RIGHT, 0.39) * hold_rotation
			var fraction := GRIP_START if raising else 1.0 - GRIP_START
			result.rotation_track_insert_key(next, result.length * fraction, low)
		result.rotation_track_insert_key(next, result.length, last)
	animator.stop()
	return result
