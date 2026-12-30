extends Node3D
## Seated pose plus shared procedural motion, without collision or root motion.
const MOUNT = preload("res://assets/kangaroo/kangaroo.glb")
const RIDER = preload("res://assets/characters/base15.scn")
const Outfit = preload("res://scripts/characters/base15_appearance.gd")
@export var appearance: Outfit
static var seated: AnimationLibrary
@export var seat_position := Vector3(0, 1.02, -0.42)
var body_exposure := 1.0
var rig: Skeleton3D
var motion: Node3D
var rider_rest: Dictionary = {}
var rider_hands: Array[Dictionary] = []
static var softened_meshes: Dictionary = {}
static var neck_contacts: Dictionary = {}
var last_lean := INF
var last_rig_transform: Transform3D
var last_visual_transform: Transform3D
var last_motion_transform: Transform3D

func _ready() -> void:
	var mount := MOUNT.instantiate()
	add_child(mount)
	var bounds := AABB()
	var found := false
	for mesh: MeshInstance3D in mount.find_children("*", "MeshInstance3D", true, false):
		if not mesh.name.to_lower().begins_with("kangaroo"):
			mesh.hide()
			continue
		mesh.mesh = soften_normals(mesh.mesh)
		var local_bounds: AABB = (global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
		bounds = bounds.merge(local_bounds) if found else local_bounds
		found = true
	if found and bounds.size.y > 0.001:
		var factor := 1.65 / bounds.size.y
		mount.scale *= factor
		mount.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor
	# Imported animal faces +Z, while the camera-relative controller faces -Z.
	mount.rotate_y(PI)
	mount.position = Basis(Vector3.UP, PI) * mount.position
	var rider := RIDER.instantiate()
	rider.appearance = appearance
	rider.scale = Vector3.ONE * 0.48
	add_child(rider)
	var animator: AnimationPlayer = rider.find_child("AnimationPlayer", true, false)
	if not seated:
		var source := preload("res://assets/reanimated-char/character-medium.glb").instantiate()
		var driving: Animation = source.get_node("AnimationPlayer").get_animation("Driving").duplicate()
		preload("res://scripts/character_animations.gd").limit_finger_curl(driving,source.get_node("Scene/Root/Skeleton3D"))
		seated = AnimationLibrary.new()
		seated.add_animation("Driving",driving)
		source.free()
	animator.add_animation_library("Mounted",seated)
	animator.play("Mounted/Driving")
	animator.advance(0)
	animator.stop(true)
	animator.active = false
	rig = rider.find_child("Skeleton3D", true, false)
	rider.rotation.y = PI
	# Align the posed hip after applying orientation and scale, in the same space
	# as the saddle. Subtracting the unrotated hip offsets the rider behind it.
	var hips := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hips")).origin)
	rider.global_position += to_global(seat_position) - hips
	# Driving has parallel thighs for a vehicle seat. Straddle the animal instead:
	# knees outside the torso, feet hanging down its flanks, hands near its neck.
	for side in ["Left", "Right"]:
		# Bone names belong to the rotated rider. Read the actual hip side in
		# mount space rather than assuming Left means +X in both spaces.
		var hip_local := to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone(side + "UpLeg")).origin))
		var sign_x := signf(hip_local.x)
		var leg_pole := rig.global_basis.inverse() * global_basis * Vector3(sign_x, 0, -1)
		var arm_pole := rig.global_basis.inverse() * global_basis * Vector3(sign_x, -0.4, 0)
		var foot := rig.find_bone(side + "Foot")
		var foot_basis := rig.get_bone_global_pose(foot).basis
		pose_limb(side + "UpLeg", side + "Leg", side + "Foot", to_global(Vector3(sign_x * 0.32, 0.65, -0.26)), leg_pole.normalized())
		set_bone_basis(foot, foot_basis)
		var hand := rig.find_bone(side + "Hand")
		var hand_basis := rig.get_bone_global_pose(hand).basis
		var contact := neck_contact(mount, sign_x)
		# Aim the palm rather than the wrist at the animal surface.
		var index := rig.find_bone(side + "HandIndex1")
		var palm_offset := rig.global_basis * hand_basis * rig.get_bone_pose(index).origin * 0.5
		pose_limb(side + "Arm", side + "ForeArm", side + "Hand", contact - palm_offset, arm_pole.normalized())
		set_bone_basis(hand, hand_basis)
	rider.pose.material.set_shader_parameter("rider_exposure",body_exposure)
	rider.pose.material.set_shader_parameter("shadow_fill",0.265)
	# Assemble after pose fitting, preserving all mount-relative contact points.
	motion = preload("res://scripts/minigames/kangaroo/presentation/mounted_motion.gd").new()
	motion.actor = get_parent()
	add_child(motion)
	mount.reparent(motion)
	rider.reparent(motion)
	var animal_rig := preload("res://scripts/minigames/kangaroo/presentation/kangaroo_rig.gd").new()
	motion.add_child(animal_rig)
	animal_rig.build(mount)
	motion.animal_rig = animal_rig
	for bone_name in ["Spine", "Head", "LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand"]:
		var bone := rig.find_bone(bone_name)
		rider_rest[bone] = rig.get_bone_pose_rotation(bone)
	for side in ["Left", "Right"]:
		var hand := rig.find_bone(side + "Hand")
		var target := motion.to_local(rig.to_global(rig.get_bone_global_pose(hand).origin))
		rider_hands.append({"side": side, "target": target, "basis": rig.get_bone_global_pose(hand).basis})
	motion.rider_visual = self

func animate_rider(lean: float) -> void:
	if lean == last_lean and rig.global_transform == last_rig_transform and global_transform == last_visual_transform and motion.global_transform == last_motion_transform:
		return
	last_lean = lean
	last_rig_transform = rig.global_transform
	last_visual_transform = global_transform
	last_motion_transform = motion.global_transform
	for bone: int in rider_rest:
		rig.set_bone_pose_rotation(bone, rider_rest[bone])
	var spine := rig.find_bone("Spine")
	var head := rig.find_bone("Head")
	rig.set_bone_pose_rotation(spine, rider_rest[spine] * Quaternion(Vector3.RIGHT, lean))
	rig.set_bone_pose_rotation(head, rider_rest[head] * Quaternion(Vector3.RIGHT, -lean * 0.65))
	for hand: Dictionary in rider_hands:
		var side: String = hand.side
		var pole := rig.global_basis.inverse() * global_basis * Vector3(-1 if side == "Left" else 1, -0.4, 0)
		pose_limb(side + "Arm", side + "ForeArm", side + "Hand", motion.to_global(hand.target), pole.normalized())
		set_bone_basis(rig.find_bone(side + "Hand"), hand.basis)

static func soften_normals(source: Mesh) -> ArrayMesh:
	if softened_meshes.has(source):
		return softened_meshes[source]
	var result := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var groups: Dictionary = {}
		# Join shading across duplicated UV vertices without welding geometry/UVs.
		for i in vertices.size():
			var key := vertices[i].snapped(Vector3.ONE * 0.00001)
			if not groups.has(key):
				groups[key] = []
			groups[key].append(i)
		var softened := normals.duplicate()
		for group: Array in groups.values():
			for i: int in group:
				var average := Vector3.ZERO
				for j: int in group:
					# Preserve pronounced folds, ears and silhouette edges.
					if normals[i].dot(normals[j]) >= cos(deg_to_rad(50)):
						average += normals[j]
				softened[i] = normals[i].lerp(average.normalized(), 0.7).normalized()
		arrays[Mesh.ARRAY_NORMAL] = softened
		# Regenerate tangent space to match the modified normals, retaining UVs.
		arrays[Mesh.ARRAY_TANGENT] = null
		var builder := SurfaceTool.new()
		var temporary := ArrayMesh.new()
		temporary.add_surface_from_arrays(source.surface_get_primitive_type(surface), arrays)
		builder.create_from(temporary, 0)
		if arrays[Mesh.ARRAY_TEX_UV] != null:
			builder.generate_tangents()
		builder.commit(result)
		result.surface_set_material(surface, source.surface_get_material(surface))
	softened_meshes[source] = result
	return result

func neck_contact(mount: Node3D, side: float) -> Vector3:
	var cache_key := [MOUNT, mount.transform, side]
	if neck_contacts.has(cache_key):
		return to_global(neck_contacts[cache_key])
	var start := to_global(Vector3(side, 1.28, -0.65))
	var end := to_global(Vector3(0, 1.28, -0.65))
	var nearest := INF
	var contact := to_global(Vector3(side * 0.1, 1.28, -0.65))
	# One-time triangle query, independent of gameplay collision shapes.
	for mesh: MeshInstance3D in mount.find_children("*", "MeshInstance3D", true, false):
		if not mesh.visible or mesh.mesh == null:
			continue
		var faces := mesh.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var hit = Geometry3D.segment_intersects_triangle(start, end, mesh.to_global(faces[i]), mesh.to_global(faces[i + 1]), mesh.to_global(faces[i + 2]))
			if hit != null and start.distance_squared_to(hit) < nearest:
				nearest = start.distance_squared_to(hit)
				contact = hit
	neck_contacts[cache_key] = to_local(contact)
	return contact

func pose_limb(upper_name: String, lower_name: String, tip_name: String, world_target: Vector3, pole: Vector3) -> void:
	var upper := rig.find_bone(upper_name)
	var lower := rig.find_bone(lower_name)
	var tip := rig.find_bone(tip_name)
	var start := rig.get_bone_global_pose(upper).origin
	var joint := rig.get_bone_global_pose(lower).origin
	var end := rig.get_bone_global_pose(tip).origin
	var first := start.distance_to(joint)
	var second := joint.distance_to(end)
	var offset := rig.to_local(world_target) - start
	var axis := offset.normalized()
	var reach := clampf(offset.length(), absf(first - second) + 0.001, first + second - 0.001)
	var cosine := clampf((first * first + reach * reach - second * second) / (2 * first * reach), -1, 1)
	var bend := (pole - axis * pole.dot(axis)).normalized()
	var knee := start + first * (axis * cosine + bend * sqrt(1 - cosine * cosine))
	set_bone_basis(upper, Basis(Quaternion((joint - start).normalized(), (knee - start).normalized())) * rig.get_bone_global_pose(upper).basis)
	joint = rig.get_bone_global_pose(lower).origin
	end = rig.get_bone_global_pose(tip).origin
	set_bone_basis(lower, Basis(Quaternion((end - joint).normalized(), (start + axis * reach - joint).normalized())) * rig.get_bone_global_pose(lower).basis)

func set_bone_basis(bone: int, basis: Basis) -> void:
	var parent := rig.get_bone_parent(bone)
	var parent_basis := rig.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	rig.set_bone_pose_rotation(bone, (parent_basis.inverse() * basis).orthonormalized().get_rotation_quaternion())

