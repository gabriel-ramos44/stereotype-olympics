extends RefCounted

static var shared_library: AnimationLibrary

static func get_library(source: AnimationPlayer, skeleton: Skeleton3D) -> AnimationLibrary:
	if shared_library != null:
		return shared_library
	var library := AnimationLibrary.new()
	var clips := ["Idle", "Sprint", "Crouch Idle", "Jump Start", "Jump", "Jump Land", "Overhand Throw", "Hit Chest", "Hit Head", "Death 01", "Celebration", "Dodge Left", "Dodge Right", "Roll", "Slide Start", "Slide", "Slide Exit"]
	for prefix in ["Walk", "Jog", "Crouch"]:
		for direction in ["Forward", "Backward", "Left", "Right", "Forward Left", "Forward Right", "Backward Left", "Backward Right"]:
			clips.append(prefix + " " + direction)
	clips.append_array(["Ninja Jump Start", "Ninja Jump Idle"])
	for key in clips:
		assert(source.has_animation(key), "Missing Cinevva clip: " + key)
		var clip: Animation = source.get_animation(key).duplicate()
		clip.loop_mode = Animation.LOOP_LINEAR if key.begins_with("Walk") or key.begins_with("Jog") or key.begins_with("Crouch") or key in ["Idle", "Sprint", "Jump", "Ninja Jump Idle"] else Animation.LOOP_NONE
		limit_finger_curl(clip, skeleton)
		library.add_animation(key, clip)
	shared_library = library
	return shared_library

# Imported fists were authored for a mitten. Keep small gestures intact on the longer digits.
static func limit_finger_curl(clip: Animation, skeleton: Skeleton3D) -> void:
	for track in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var joint := String(clip.track_get_path(track).get_concatenated_subnames())
		if not (joint.contains("HandIndex") or joint.contains("HandThumb")):
			continue
		var bone := skeleton.find_bone(joint)
		if bone < 0:
			continue
		var limit := 0.45 if joint.contains("Thumb") else (0.21 if joint.ends_with("1") else 0.34)
		var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
		for key in clip.track_get_key_count(track):
			var rotation: Quaternion = clip.track_get_key_value(track, key)
			var angle := rest.angle_to(rotation)
			if angle > limit:
				clip.track_set_key_value(track, key, rest.slerp(rotation, limit / angle))

static func relax_fingers(clip: Animation, skeleton: Skeleton3D, folded: bool) -> void:
	for track in clip.get_track_count():
		if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var name_in_rig := clip.track_get_path(track).get_concatenated_subnames()
		if not ("HandIndex" in name_in_rig or "HandThumb" in name_in_rig):
			continue
		var rest := skeleton.get_bone_rest(skeleton.find_bone(name_in_rig)).basis.get_rotation_quaternion()
		var amount := 0.88 if "HandIndex" in name_in_rig else 0.52
		if folded:
			amount = 0.09 if "HandIndex" in name_in_rig else 0.06
		for key in clip.track_get_key_count(track):
			var rotation: Quaternion = clip.track_get_key_value(track, key)
			clip.track_set_key_value(track, key, rotation.slerp(rest, amount))
