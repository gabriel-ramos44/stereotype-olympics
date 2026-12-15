extends Node3D
## Static seated presentation, independent of the race actor roster and physics.
const MODEL = preload("res://assets/reanimated-char/character-medium.glb")
var appearance: Resource
var visual: Node3D
var rig: Skeleton3D
var scooter: Node3D
static var materials := {}

func _ready() -> void:
	scooter = get_parent()
	visual = MODEL.instantiate()
	add_child(visual)
	scale = Vector3.ONE * (0.48 / scooter.scale.x)
	var animator: AnimationPlayer = visual.find_child("AnimationPlayer", true, false)
	animator.play("Driving")
	animator.advance(0)
	animator.stop(true)
	animator.active = false
	rig = visual.find_child("Skeleton3D", true, false)
	var spine := rig.find_bone("Spine")
	var head := rig.find_bone("Head")
	var head_basis := rig.get_bone_global_pose(head).basis
	rig.set_bone_pose_rotation(spine, rig.get_bone_pose_rotation(spine) * Quaternion(Vector3.RIGHT, 0.75))
	set_bone_basis(head, head_basis)
	if appearance != null:
		if not materials.has(appearance):
			materials[appearance] = preload("res://scripts/characters/facial_pose.gd").new(appearance).material
		for mesh in visual.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh != null and mesh.mesh.get_surface_count() == 1:
				var original: Material = mesh.mesh.surface_get_material(0)
				if original != null and original.resource_name == "skin":
					mesh.material_override = materials[appearance]
	var seat: Node3D = scooter.find_child("seat_rider", true, false)
	global_position += seat.global_position - rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hips")).origin)
	for side in ["Left", "Right"]:
		var suffix := "L" if side == "Left" else "R"
		var grip: Node3D = scooter.find_child("grip_" + suffix, true, false)
		var foot: Node3D = scooter.find_child("foot_" + suffix, true, false)
		var hand := rig.find_bone(side + "Hand")
		var index := rig.find_bone(side + "HandIndex1")
		var hand_basis := rig.get_bone_global_pose(hand).basis
		var palm_offset := rig.global_basis * hand_basis * rig.get_bone_pose(index).origin * 0.5
		solve(side + "Arm", side + "ForeArm", side + "Hand", grip.global_position - palm_offset, Vector3(-1 if side == "Right" else 1, -0.5, -0.2))
		set_bone_basis(hand, hand_basis)
		solve(side + "UpLeg", side + "Leg", side + "Foot", foot.global_position + Vector3.UP * 0.035, Vector3(0, 0, 1))
		set_bone_basis(rig.find_bone(side + "Foot"), Basis.IDENTITY)

func solve(upper_name: String, lower_name: String, end_name: String, world_goal: Vector3, pole: Vector3) -> void:
	var upper := rig.find_bone(upper_name)
	var lower := rig.find_bone(lower_name)
	var end := rig.find_bone(end_name)
	var start := rig.get_bone_global_pose(upper).origin
	var joint := rig.get_bone_global_pose(lower).origin
	var tip := rig.get_bone_global_pose(end).origin
	var first := start.distance_to(joint)
	var second := joint.distance_to(tip)
	var offset := rig.to_local(world_goal) - start
	var axis := offset.normalized()
	var reach := clampf(offset.length(), absf(first - second) + 0.001, first + second - 0.001)
	var cosine := clampf((first * first + reach * reach - second * second) / (2 * first * reach), -1, 1)
	var bend := (pole - axis * pole.dot(axis)).normalized()
	var desired := start + axis * first * cosine + bend * first * sqrt(1 - cosine * cosine)
	set_bone_basis(upper, Basis(Quaternion((joint - start).normalized(), (desired - start).normalized())) * rig.get_bone_global_pose(upper).basis)
	joint = rig.get_bone_global_pose(lower).origin
	tip = rig.get_bone_global_pose(end).origin
	set_bone_basis(lower, Basis(Quaternion((tip - joint).normalized(), (start + axis * reach - joint).normalized())) * rig.get_bone_global_pose(lower).basis)

func set_bone_basis(bone: int, basis: Basis) -> void:
	var parent := rig.get_bone_parent(bone)
	var parent_basis := rig.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	rig.set_bone_pose_rotation(bone, (parent_basis.inverse() * basis).orthonormalized().get_rotation_quaternion())
