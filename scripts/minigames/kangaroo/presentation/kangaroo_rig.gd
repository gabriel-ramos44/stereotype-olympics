extends Node3D
## Initial procedural rig in mount coordinates. Original GLB stays untouched.
var skeleton: Skeleton3D
static var mesh_cache: Dictionary = {}

func build(mount: Node3D) -> void:
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	add_child(skeleton)
	var definitions := [
		["Root", -1, Vector3(0, 0, 0)],
		["Hips", 0, Vector3(0, 0.65, -0.15)],
		["Spine", 1, Vector3(0, 0.95, -0.4)],
		["Neck", 2, Vector3(0, 1.2, -0.65)],
		["Head", 3, Vector3(0, 1.42, -0.8)],
		["TailBase", 1, Vector3(0, 0.35, 0.2)],
		["TailMiddle", 5, Vector3(0, 0.13, 0.65)],
		["TailTip", 6, Vector3(0, 0.05, 1.1)]]
	for side in [-1.0, 1.0]:
		var prefix := "Left" if side < 0 else "Right"
		var leg := definitions.size()
		definitions.append([prefix + "Thigh", 1, Vector3(side * 0.16, 0.57, -0.08)])
		definitions.append([prefix + "Shin", leg, Vector3(side * 0.18, 0.30, -0.32)])
		definitions.append([prefix + "Foot", leg + 1, Vector3(side * 0.18, 0.07, -0.12)])
		var arm := definitions.size()
		definitions.append([prefix + "Arm", 2, Vector3(side * 0.13, 1.02, -0.58)])
		definitions.append([prefix + "Forearm", arm, Vector3(side * 0.17, 0.78, -0.65)])
		definitions.append([prefix + "Hand", arm + 1, Vector3(side * 0.17, 0.65, -0.77)])
	for definition: Array in definitions:
		var index := skeleton.get_bone_count()
		skeleton.add_bone(definition[0])
		var parent: int = definition[1]
		skeleton.set_bone_parent(index, parent)
		var origin: Vector3 = definition[2]
		if parent >= 0:
			origin -= definitions[parent][2]
		skeleton.set_bone_rest(index, Transform3D(Basis.IDENTITY, origin))
	skeleton.reset_bone_poses()
	var skin := skeleton.create_skin_from_rest_transforms()
	for source: MeshInstance3D in mount.find_children("*", "MeshInstance3D", true, false):
		if not source.visible or source.mesh == null:
			continue
		var mesh := ArrayMesh.new()
		var local := global_transform.affine_inverse() * source.global_transform
		var cache_key := [source.mesh, local]
		if mesh_cache.has(cache_key):
			mesh = mesh_cache[cache_key]
		for surface in (0 if mesh_cache.has(cache_key) else source.mesh.get_surface_count()):
			var arrays := source.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var bones := PackedInt32Array()
			var weights := PackedFloat32Array()
			bones.resize(vertices.size() * 4)
			weights.resize(vertices.size() * 4)
			for i in vertices.size():
				vertices[i] = local * vertices[i]
				normals[i] = (local.basis.inverse().transposed() * normals[i]).normalized()
				var candidates: Array = []
				# Anatomical regions prevent a foot pulling the tail or a forearm
				# pulling the torso merely because their rest positions are close.
				var allowed := region_bones(vertices[i])
				for bone: int in allowed:
					var distance := vertices[i].distance_squared_to(definitions[bone][2])
					candidates.append([distance, bone])
				candidates.sort_custom(func(a, b): return a[0] < b[0])
				var total := 0.0
				for j in mini(4, candidates.size()):
					bones[i * 4 + j] = candidates[j][1]
					weights[i * 4 + j] = 1.0 / pow(maxf(candidates[j][0], 0.001), 3)
					total += weights[i * 4 + j]
				for j in 4:
					weights[i * 4 + j] /= total
				# Continuous hip-to-tail transition keeps the tail root attached
				# while large leg swings pass beside it.
				if vertices[i].z > 0 and vertices[i].y < 0.65:
					var tail_blend := smoothstep(0.12, 0.55, vertices[i].z)
					var tail_segment := clampf((vertices[i].z - 0.2) / 0.45, 0, 2)
					var first_tail := mini(int(tail_segment), 1)
					var fraction := tail_segment - first_tail
					bones[i * 4] = 1
					bones[i * 4 + 1] = 5 + first_tail
					bones[i * 4 + 2] = 6 + first_tail
					bones[i * 4 + 3] = 0
					weights[i * 4] = 1 - tail_blend
					weights[i * 4 + 1] = tail_blend * (1 - fraction)
					weights[i * 4 + 2] = tail_blend * fraction
					weights[i * 4 + 3] = 0
			arrays[Mesh.ARRAY_VERTEX] = vertices
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TANGENT] = null
			arrays[Mesh.ARRAY_BONES] = bones
			arrays[Mesh.ARRAY_WEIGHTS] = weights
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			mesh.surface_set_material(surface, source.mesh.surface_get_material(surface))
		mesh_cache[cache_key] = mesh
		var instance := MeshInstance3D.new()
		instance.name = "SkinnedKangaroo"
		instance.mesh = mesh
		instance.skin = skin
		add_child(instance)
		instance.skeleton = instance.get_path_to(skeleton)
		source.hide()

func region_bones(point: Vector3) -> Array:
	if point.z > 0.18 and point.y < 0.65:
		return [1, 5, 6, 7] # Blend the tail root into the haunch, no seam.
	if point.y > 1.28:
		return [4] # Keep face and ears rigid.
	var leg := 8 if point.x < 0 else 14
	if point.y < 0.6 and point.z < 0.25:
		return [1, leg, leg + 1, leg + 2]
	if absf(point.x) > 0.12 and point.z < -0.5 and point.y < 1.05:
		return [leg + 3, leg + 4, leg + 5]
	return [1, 2, 3, 4]

const REST_ANKLE := Vector2(0.07, -0.12)
var ankle_pose := REST_ANKLE
var toe_angle := 0.0
var tail_mid := 0.0
var tail_tip := 0.0

func reset_motion() -> void:
	ankle_pose = REST_ANKLE
	toe_angle = 0
	tail_mid = 0
	tail_tip = 0
	skeleton.reset_bone_poses()

func animate_pose(phase: float, weight: float, airborne: bool, rise: float, impact: float, delta: float, lateral_weight := 0.0) -> void:
	var stride := sin(phase)
	var flight := clampf((1.0 - rise) * 0.5, 0, 1)
	var tuck := sin(PI * flight) if airborne else 0.0
	# The ankle sweeps back during support and lifts only on its forward return.
	var recovery := maxf(0, -cos(phase))
	var target := REST_ANKLE + Vector2(0.18 * recovery * recovery, 0.25 * stride) * weight
	var pitch_target := -0.32 * recovery * weight
	if airborne:
		# One continuous arc through push-off, recovery and forward reach.
		target = REST_ANKLE + Vector2(0.25 * tuck * tuck, 0.27 * sin(TAU * flight)) 
		pitch_target = -0.74 * tuck * (1 - smoothstep(0.55, 0.92, flight))
	ankle_pose = ankle_pose.lerp(target, 1 - exp(-30 * delta))
	toe_angle = lerpf(toe_angle, pitch_target, 1 - exp(-24 * delta))
	for side in ["Left", "Right"]:
		var lateral := -0.18 if side == "Left" else 0.18
		var foot_target := Vector3(lateral, ankle_pose.x, ankle_pose.y)
		if not airborne:
			var side_phase := phase + (PI if side == "Left" else 0.0)
			var blend := absf(lateral_weight) * weight
			foot_target.x += sin(side_phase) * lateral_weight * weight * .10
			foot_target.y = lerpf(foot_target.y, REST_ANKLE.x + maxf(0, cos(side_phase)) * .075, blend)
			foot_target.z = lerpf(foot_target.z, REST_ANKLE.y, blend)
		pose_leg(side, foot_target, toe_angle * (1 - absf(lateral_weight)) if not airborne else toe_angle)
		rotate_bone(side + "Arm", -0.25 * tuck + stride * weight * 0.18)
		rotate_bone(side + "Forearm", 0.4 * tuck - stride * weight * 0.28)
	var tail_base := 0.18 * tuck + 0.12 * stride * weight - 0.08 * impact
	tail_mid = lerpf(tail_mid, tail_base * 0.7, 1 - exp(-12 * delta))
	tail_tip = lerpf(tail_tip, tail_mid * 0.65, 1 - exp(-9 * delta))
	rotate_bone("TailBase", tail_base)
	rotate_bone("TailMiddle", tail_mid)
	rotate_bone("TailTip", tail_tip)

func pose_leg(side: String, target: Vector3, foot_pitch: float) -> void:
	var upper := skeleton.find_bone(side + "Thigh")
	var lower := skeleton.find_bone(side + "Shin")
	var foot := skeleton.find_bone(side + "Foot")
	for bone in [upper, lower, foot]:
		skeleton.set_bone_pose_rotation(bone, Quaternion.IDENTITY)
	var start := skeleton.get_bone_global_pose(upper).origin
	var joint := skeleton.get_bone_global_pose(lower).origin
	var end := skeleton.get_bone_global_pose(foot).origin
	var first := start.distance_to(joint)
	var second := joint.distance_to(end)
	var offset := target - start
	var axis := offset.normalized()
	var reach := clampf(offset.length(), absf(first - second) + 0.001, first + second - 0.001)
	var cosine := clampf((first * first + reach * reach - second * second) / (2 * first * reach), -1, 1)
	var pole := Vector3.FORWARD
	var bend := (pole - axis * pole.dot(axis)).normalized()
	var knee := start + first * (axis * cosine + bend * sqrt(1 - cosine * cosine))
	var upper_rotation := Quaternion((joint - start).normalized(), (knee - start).normalized())
	set_bone_global_basis(upper, Basis(Quaternion.IDENTITY.slerp(upper_rotation, 0.65)))
	joint = skeleton.get_bone_global_pose(lower).origin
	end = skeleton.get_bone_global_pose(foot).origin
	var lower_rotation := Quaternion((end - joint).normalized(), (start + axis * reach - joint).normalized())
	set_bone_global_basis(lower, Basis(Quaternion.IDENTITY.slerp(lower_rotation, 0.8)) * skeleton.get_bone_global_pose(lower).basis)
	set_bone_global_basis(foot, Basis(Vector3.RIGHT, foot_pitch))

func set_bone_global_basis(bone: int, basis: Basis) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var parent_basis := skeleton.get_bone_global_pose(parent).basis
	skeleton.set_bone_pose_rotation(bone, (parent_basis.inverse() * basis).orthonormalized().get_rotation_quaternion())

func rotate_bone(bone_name: String, angle: float) -> void:
	skeleton.set_bone_pose_rotation(skeleton.find_bone(bone_name), Quaternion(Vector3.RIGHT, angle))


