extends RefCounted
## Reuses authored stepping, with heading separated from the anchored rig pose.

const SOURCES := {
	"PassengerTurnLeft": "Turn 90 Left",
	"PassengerTurnRight": "Turn 90 Right",
	"PassengerTurnWideLeft": "Turn180 Left Root Motion",
	"PassengerTurnWideRight": "Turn180 Right Root Motion",
}
static var heading_curves: Dictionary = {}
static var lower_tracks: Dictionary = {}

static func add_clips(animator: AnimationPlayer, skeleton: Skeleton3D, library: AnimationLibrary) -> void:
	for key: String in SOURCES:
		var source_name: String = SOURCES[key]
		var source := animator.get_animation(source_name)
		var result: Animation = source.duplicate()
		result.loop_mode = Animation.LOOP_NONE
		# The 90-degree clips end with a long stationary hold; keep the actual step.
		result.length = minf(1.2, source.length) if source_name.begins_with("Turn 90") else source.length
		var hips := skeleton.find_bone("Hips")
		var spine := skeleton.find_bone("Spine")
		var hips_rotation := -1
		var hips_position := -1
		for track in range(result.get_track_count() - 1, -1, -1):
			var path := result.track_get_path(track)
			# Keep bone tracks only: labelled Root Motion must never move scene nodes.
			if path.get_subname_count() == 0 or skeleton.find_bone(path.get_subname(0)) < 0:
				result.remove_track(track)
		for track in range(result.get_track_count()):
			if result.track_get_path(track).get_subname(0) != "Hips":
				continue
			if result.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				hips_rotation = track
			elif result.track_get_type(track) == Animation.TYPE_POSITION_3D:
				hips_position = track
		assert(hips_rotation >= 0 and hips_position >= 0)
		var rotation_path := result.track_get_path(hips_rotation)
		var position_path := result.track_get_path(hips_position)
		result.remove_track(maxi(hips_rotation, hips_position))
		result.remove_track(mini(hips_rotation, hips_position))
		hips_rotation = result.add_track(Animation.TYPE_ROTATION_3D)
		result.track_set_path(hips_rotation, rotation_path)
		hips_position = result.add_track(Animation.TYPE_POSITION_3D)
		result.track_set_path(hips_position, position_path)
		var count := ceili(result.length * 30.0)
		var headings := PackedFloat32Array()
		var previous_yaw := 0.0
		var heading := 0.0
		var pivot := Vector3.ZERO
		for sample in range(count + 1):
			var time := result.length * sample / count
			animator.play(source_name, 0.0)
			animator.seek(minf(time, source.length - 0.001), true)
			animator.advance(0.0)
			var pose := skeleton.get_bone_global_pose(hips)
			var yaw := pose.basis.get_euler().y
			if sample == 0:
				pivot = pose.origin
			else:
				heading += wrapf(yaw - previous_yaw, -PI, PI)
			previous_yaw = yaw
			headings.append(heading)
			var correction := Basis(Vector3.UP, -heading)
			var parent_pose := skeleton.get_bone_global_pose(skeleton.get_bone_parent(hips))
			var local_basis := parent_pose.basis.inverse() * correction * pose.basis
			var local_position := parent_pose.affine_inverse() * (pivot + correction * (pose.origin - pivot))
			result.rotation_track_insert_key(hips_rotation, time, local_basis.orthonormalized().get_rotation_quaternion())
			result.position_track_insert_key(hips_position, time, local_position)
		var curve := Curve.new()
		var progress := 0.0
		for sample in range(count + 1):
			progress = maxf(progress, clampf(headings[sample] / headings[count], 0.0, 1.0))
			curve.add_point(Vector2(float(sample) / count, progress))
		heading_curves[key] = curve
		var tracks: Array[Dictionary] = []
		for track in range(result.get_track_count()):
			var bone := skeleton.find_bone(result.track_get_path(track).get_subname(0))
			var ancestor := bone
			var upper := false
			while ancestor >= 0:
				if ancestor == spine:
					upper = true
					break
				ancestor = skeleton.get_bone_parent(ancestor)
			if not upper:
				tracks.append({"bone": bone, "track": track, "type": result.track_get_type(track)})
		lower_tracks[key] = tracks
		library.add_animation(key, result)
	animator.stop()

static func choose_clip(angle: float) -> String:
	if absf(angle) > PI * 0.67:
		return "PassengerTurnWideLeft" if angle > 0.0 else "PassengerTurnWideRight"
	return "PassengerTurnLeft" if angle > 0.0 else "PassengerTurnRight"

static func progress(clip: String, fraction: float) -> float:
	return heading_curves[clip].sample(clampf(fraction, 0.0, 1.0))

static func apply_lower(skeleton: Skeleton3D, animation: Animation, clip: String, fraction: float) -> void:
	var time := clampf(fraction, 0.0, 1.0) * animation.length
	var weight := minf(smoothstep(0.0, 0.12, fraction), smoothstep(0.0, 0.12, 1.0 - fraction))
	for entry: Dictionary in lower_tracks[clip]:
		var bone: int = entry["bone"]
		var track: int = entry["track"]
		match entry["type"]:
			Animation.TYPE_ROTATION_3D:
				skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(animation.rotation_track_interpolate(track, time), weight))
			Animation.TYPE_POSITION_3D:
				skeleton.set_bone_pose_position(bone, skeleton.get_bone_pose_position(bone).lerp(animation.position_track_interpolate(track, time), weight))
			Animation.TYPE_SCALE_3D:
				skeleton.set_bone_pose_scale(bone, skeleton.get_bone_pose_scale(bone).lerp(animation.scale_track_interpolate(track, time), weight))
