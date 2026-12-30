extends "res://scripts/minigames/push/push_pose.gd"
## Wrist alignment and arm solve for Knife Step fighters.
var grip: Node3D
var hide_head := false
var palm_offset := Vector3.ZERO
var hand_alignment := Basis.IDENTITY
var grip_error := 0.0
static var sword_fingers: Dictionary = {}

func _ready() -> void:
	super._ready()
	var rig := get_skeleton()
	var index := rig.find_bone("RightHandIndex1")
	var knuckle := rig.get_bone_rest(index).origin
	var thumb := rig.get_bone_rest(rig.find_bone("RightHandThumb1")).origin
	# Across the palm toward the thumb is the handle axis. The knuckles
	# extend forward from the wrist, across the handle rather than along it.
	var forward := knuckle.normalized()
	var thumb_side := thumb.slide(forward).normalized()
	var palm_frame := Basis(thumb_side.cross(-forward), thumb_side, -forward)
	hand_alignment = Basis(Vector3.UP, -0.75) * Basis(Vector3.RIGHT, -0.18) * palm_frame.inverse()
	# Offset in rig units, toward the inside of the curled fingers.
	palm_offset = knuckle * 0.95 + Vector3(0, 0, -0.055)
	if sword_fingers.is_empty():
		var source := preload("res://assets/reanimated-char/character-medium.glb").instantiate()
		var animator: AnimationPlayer = source.find_child("AnimationPlayer", true, false)
		var clip := animator.get_animation("Sword Idle")
		for track in clip.get_track_count():
			if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				var bone_name := String(clip.track_get_path(track).get_concatenated_subnames())
				if bone_name.begins_with("RightHand") and bone_name != "RightHand":
					sword_fingers[bone_name] = clip.rotation_track_interpolate(track, 0.2)
		source.free()
	fingers.clear()
	for bone in range(rig.get_bone_count()):
		var bone_name := rig.get_bone_name(bone)
		if bone_name.begins_with("RightHand") and bone_name != "RightHand" and not bone_name.ends_with("End"):
			fingers.append(bone)

func _process_modification() -> void:
	var rig := get_skeleton()
	if rig == null or not is_instance_valid(grip):
		return
	var shoulder := rig.get_bone_global_pose(upper).origin
	var elbow := rig.get_bone_global_pose(lower).origin
	var wrist := rig.get_bone_global_pose(hand).origin
	var desired_basis := (rig.global_basis.inverse() * grip.global_basis * hand_alignment).orthonormalized()
	var goal := rig.to_local(grip.global_position) - desired_basis * palm_offset
	solve_arm(rig, upper, lower, hand, -1, shoulder, elbow, wrist, goal, shoulder.distance_to(elbow), elbow.distance_to(wrist))
	set_bone_basis(rig, hand, desired_basis)
	var palm_world := rig.to_global(rig.get_bone_global_pose(hand) * palm_offset)
	grip_error = palm_world.distance_to(grip.global_position)
	for bone in fingers:
		if rig.get_bone_name(bone).begins_with("Right"):
			var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
			var fallback := rest * Quaternion(Vector3.RIGHT, -1.15)
			rig.set_bone_pose_rotation(bone, sword_fingers.get(String(rig.get_bone_name(bone)), fallback))
	if hide_head:
		rig.set_bone_pose_scale(head, Vector3.ONE * 0.001)
