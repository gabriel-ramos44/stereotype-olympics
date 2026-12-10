extends RefCounted
## Freeze each existing seated pose, reclining the torso and tipping the head back.

const Rig = preload("res://scripts/minigames/japan_subway/subway_phone_animation.gd")

static func build(animator: AnimationPlayer, skeleton: Skeleton3D, source_clip: String) -> Animation:
	var source := animator.get_animation(source_clip)
	animator.play(source_clip, 0.0)
	animator.seek(0.0, true)
	animator.advance(0.0)
	var spine := skeleton.find_bone("Spine")
	Rig.set_global_basis(skeleton, spine, Basis(Vector3.RIGHT, -0.12) * skeleton.get_bone_global_pose(spine).basis)
	var head := skeleton.find_bone("Head")
	Rig.set_global_basis(skeleton, head, Basis(Vector3.RIGHT, -0.95))
	var result := source.duplicate() as Animation
	result.loop_mode = Animation.LOOP_NONE
	result.length = 0.5
	for track in range(result.get_track_count()):
		var kind := result.track_get_type(track)
		var path := result.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var bone := skeleton.find_bone(path.get_subname(0))
		if bone < 0:
			continue
		for key in range(result.track_get_key_count(track) - 1, -1, -1):
			result.track_remove_key(track, key)
		match kind:
			Animation.TYPE_ROTATION_3D:
				result.rotation_track_insert_key(track, 0.0, skeleton.get_bone_pose_rotation(bone))
			Animation.TYPE_POSITION_3D:
				result.position_track_insert_key(track, 0.0, skeleton.get_bone_pose_position(bone))
			Animation.TYPE_SCALE_3D:
				result.scale_track_insert_key(track, 0.0, skeleton.get_bone_pose_scale(bone))
	animator.stop()
	return result
