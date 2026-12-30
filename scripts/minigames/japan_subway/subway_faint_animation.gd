extends RefCounted
## Bake the seated recoil and collapse once for each leg pose.

const Rig = preload("res://scripts/minigames/japan_subway/subway_phone_animation.gd")

static func build(animator: AnimationPlayer, skeleton: Skeleton3D, source_clip: String, reaction := false) -> Animation:
	var result := animator.get_animation(source_clip).duplicate() as Animation
	result.loop_mode = Animation.LOOP_NONE
	result.length = 0.65 if reaction else 0.5
	var tracks := {}
	for track in result.get_track_count():
		var path := result.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var bone := skeleton.find_bone(path.get_subname(0))
		if bone < 0:
			continue
		tracks[track] = bone
		for key in range(result.track_get_key_count(track) - 1, -1, -1):
			result.track_remove_key(track, key)

	# Start from relaxed hands on the lap, even for waving or talking variants.
	animator.play("Sitting Idle 02", 0.0)
	animator.seek(0.0, true)
	animator.advance(0.0)
	var spine := skeleton.find_bone("Spine")
	var resting_spine := skeleton.get_bone_global_pose(spine).basis
	var relaxed := {}
	for bone in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(bone)
		while parent >= 0 and parent != spine:
			parent = skeleton.get_bone_parent(parent)
		if parent == spine:
			relaxed[bone] = skeleton.get_bone_pose_rotation(bone)
	var head := skeleton.find_bone("Head")
	# Time, spine pitch, head pitch, arm lift. The collapse starts at impact.
	var poses := [Vector4(0,-0.16,-0.36,0.44), Vector4(0.28,-0.21,-1.03,0.07), Vector4(0.5,-0.15,-0.91,-0.09)]
	if reaction:
		poses = [Vector4(0,0,0.08,0.15), Vector4(0.15,-0.22,-0.54,0.64),
			Vector4(0.35,-0.16,-0.36,0.44), Vector4(0.65,0,0.08,0)]
	for pose: Vector4 in poses:
		animator.play(source_clip, 0.0)
		animator.seek(0.0, true)
		animator.advance(0.0)
		for bone: int in relaxed:
			skeleton.set_bone_pose_rotation(bone, relaxed[bone])
		Rig.set_global_basis(skeleton, spine, Basis(Vector3.RIGHT, pose.y) * resting_spine)
		Rig.set_global_basis(skeleton, head, Basis(Vector3.RIGHT, pose.z))
		for side in ["RightArm", "LeftArm"]:
			var arm := skeleton.find_bone(side)
			Rig.set_global_basis(skeleton, arm, Basis(Vector3.RIGHT, -pose.w) * skeleton.get_bone_global_pose(arm).basis)
		for track: int in tracks:
			var bone: int = tracks[track]
			match result.track_get_type(track):
				Animation.TYPE_ROTATION_3D:
					result.rotation_track_insert_key(track, pose.x, skeleton.get_bone_pose_rotation(bone))
				Animation.TYPE_POSITION_3D:
					result.position_track_insert_key(track, pose.x, skeleton.get_bone_pose_position(bone))
				Animation.TYPE_SCALE_3D:
					result.scale_track_insert_key(track, pose.x, skeleton.get_bone_pose_scale(bone))
	animator.stop()
	return result
