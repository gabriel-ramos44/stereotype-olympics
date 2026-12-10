extends RefCounted
## A short, one-handed aerosol pose on the existing rig, baked once as keys.

const Rig = preload("res://scripts/minigames/japan_subway/subway_phone_animation.gd")

static func add_clip(animator: AnimationPlayer, skeleton: Skeleton3D, library: AnimationLibrary) -> void:
	var source := animator.get_animation("Idle")
	var clip: Animation = source.duplicate()
	clip.loop_mode = Animation.LOOP_LINEAR
	var paths: Dictionary = {}
	for track in range(clip.get_track_count() - 1, -1, -1):
		var path := clip.track_get_path(track)
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D or path.get_subname_count() == 0:
			continue
		var name := String(path.get_subname(0))
		if name in ["RightArm", "RightForeArm"] or name.begins_with("RightHand"):
			paths[skeleton.find_bone(name)] = path
			clip.remove_track(track)
	var tracks: Dictionary = {}
	for bone: int in paths:
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, paths[bone])
		tracks[bone] = track
	var count := ceili(clip.length * 10.0)
	for sample in range(count + 1):
		var time := clip.length * sample / count
		animator.play("Idle", 0.0)
		animator.seek(minf(time, clip.length - 0.001), true)
		animator.advance(0.0)
		var shoulder := Rig.position(skeleton, "RightArm")
		Rig.solve_arm(skeleton, "Right", shoulder + Vector3(0.02, -0.17, 0.43) / Rig.MODEL_SCALE, shoulder + Vector3(-0.10, -0.24, 0.18) / Rig.MODEL_SCALE)
		Rig.set_global_basis(skeleton, skeleton.find_bone("RightHand"), Basis(Vector3.UP, PI))
		for bone: int in tracks:
			var name := skeleton.get_bone_name(bone)
			if name.contains("Index") or name.contains("Thumb"):
				var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
				skeleton.set_bone_pose_rotation(bone, rest * Quaternion(Vector3.RIGHT, 0.55 if name.contains("Index") else 0.25))
			clip.rotation_track_insert_key(tracks[bone], time, skeleton.get_bone_pose_rotation(bone))
	library.add_animation("PassengerPepper", clip)
	animator.stop()
