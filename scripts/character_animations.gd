extends RefCounted

static var shared_library: AnimationLibrary

static func get_library(source: AnimationPlayer) -> AnimationLibrary:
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
		library.add_animation(key, clip)
	shared_library = library
	return shared_library
