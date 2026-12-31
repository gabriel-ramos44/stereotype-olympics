extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var sandbox = preload("res://tests/fixtures/kangaroo_fixture.gd").create()
	sandbox.capture_mouse = false
	root.add_child(sandbox)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45,-30,0)
	sandbox.add_child(sun)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = .6
	sandbox.add_child(environment)
	for i in 10:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-idle.png")
	assert(sandbox.player.visual != null and sandbox.camera.current)
	var visual = sandbox.player.visual
	var rig: Skeleton3D = visual.rig
	for side in ["Left", "Right"]:
		var hip: Vector3 = visual.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone(side + "UpLeg")).origin))
		for suffix in ["Leg", "Foot", "Hand"]:
			var point: Vector3 = visual.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone(side + suffix)).origin))
			assert(hip.x * point.x > 0, "Knees, feet and hands must stay on their anatomical side")
	# Profile view catches a rider floating behind the mount, hidden by rear view.
	sandbox.set_process(false)
	var pivot: Vector3 = sandbox.player.global_position + Vector3.UP
	sandbox.camera.position = pivot + Vector3(3, 0.3, 0)
	sandbox.camera.look_at(pivot)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-seat-profile.png")
	sandbox.camera.position = pivot + Vector3(2.3, 0.4, -2.3)
	sandbox.camera.look_at(pivot)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-seat-front.png")
	sandbox.camera.position = pivot + Vector3(0, 0.3, -3)
	sandbox.camera.look_at(pivot)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-seat-straight-front.png")
	var hands_pivot: Vector3 = sandbox.player.global_position + Vector3(0, 1.28, -0.65)
	sandbox.camera.position = hands_pivot + Vector3(0.45, 0.85, -0.65)
	sandbox.camera.look_at(hands_pivot)
	sandbox.camera.fov = 55
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-hands-close.png")
	sandbox.camera.position = hands_pivot + Vector3(-0.45, 0.85, -0.65)
	sandbox.camera.look_at(hands_pivot)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-hands-close-other.png")
	sandbox.camera.fov = 90
	sandbox.set_process(true)
	sandbox.player.move_input = Vector2(0, 1)
	for i in 60:
		await physics_frame
	assert(visual.motion.movement_weight > 0.9 and absf(visual.motion.rotation.x) > 0.001, "Ground movement animates the shared mount pivot")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-moving.png")
	sandbox.player.jump_held = true
	sandbox.player.move_input = Vector2(0, 1)
	for i in 30:
		await physics_frame
	assert(sandbox.player.position.y > 1.0, "Rendered actor actually jumps")
	assert(visual.motion.movement_weight < 0.05 and absf(visual.motion.rotation.x) > 0.01, "Air pose replaces ground gait")
	var animal_skeleton: Skeleton3D = visual.motion.animal_rig.skeleton
	assert(not animal_skeleton.get_bone_pose_rotation(animal_skeleton.find_bone("LeftShin")).is_equal_approx(Quaternion.IDENTITY), "Airborne rig bends the hind legs")
	assert(animal_skeleton.get_bone_pose_rotation(animal_skeleton.find_bone("Neck")).is_equal_approx(Quaternion.IDENTITY), "Contact-bearing neck remains stable")
	for anchor: Dictionary in visual.rider_hands:
		var hand_bone := rig.find_bone(anchor.side + "Hand")
		var actual := rig.to_global(rig.get_bone_global_pose(hand_bone).origin)
		assert(actual.distance_to(visual.motion.to_global(anchor.target)) < 0.025, "Rider lean keeps each wrist at its fitted palm contact")
	var largest_deformation := 0.0
	for skin_mesh: MeshInstance3D in visual.motion.animal_rig.find_children("*", "MeshInstance3D", true, false):
		for surface in skin_mesh.mesh.get_surface_count():
			var arrays := skin_mesh.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			for i in vertices.size():
				var deformed := Vector3.ZERO
				var total := 0.0
				for j in 4:
					var bone := bones[i * 4 + j]
					var weight := weights[i * 4 + j]
					total += weight
					deformed += (animal_skeleton.get_bone_global_pose(bone) * animal_skeleton.get_bone_global_rest(bone).affine_inverse() * vertices[i]) * weight
				assert(absf(total - 1) < 0.001 and deformed.is_finite(), "Normalized finite skinning")
				largest_deformation = maxf(largest_deformation, deformed.distance_to(vertices[i]))
	print("Maximum airborne vertex displacement: ", largest_deformation)
	assert(largest_deformation > 0.08 and largest_deformation < 0.85, "Leg recovery is visible and stays within half the mount height")
	for side in ["Left", "Right"]:
		for suffix in ["Shin", "Foot"]:
			var bone := animal_skeleton.find_bone(side + suffix)
			var parent := animal_skeleton.get_bone_parent(bone)
			var length := animal_skeleton.get_bone_global_pose(bone).origin.distance_to(animal_skeleton.get_bone_global_pose(parent).origin)
			assert(absf(length - animal_skeleton.get_bone_rest(bone).origin.length()) < 0.001, "Leg IK preserves segment lengths")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-jump.png")
	sandbox.set_process(false)
	var air_pivot: Vector3 = sandbox.player.global_position + Vector3.UP
	sandbox.camera.position = air_pivot + Vector3(2.6, 0.4, 0)
	sandbox.camera.look_at(air_pivot)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-rig-air.png")
	sandbox.set_process(true)
	root.size = Vector2i(960, 540)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-small.png")
	sandbox.player.jump_held = false
	var compressed := false
	for i in 80:
		await physics_frame
		if visual.motion.scale.y < 0.97:
			compressed = true
	assert(compressed, "Actual landing compresses the mounted pair")
	sandbox.player.reset_at(Vector3(0, 0.02, 0))
	assert(visual.motion.transform.is_equal_approx(Transform3D.IDENTITY), "Reset clears presentation motion")
	for bone in animal_skeleton.get_bone_count():
		assert(animal_skeleton.get_bone_pose_rotation(bone).is_equal_approx(Quaternion.IDENTITY), "Reset clears articulated pose")
	# Actual consecutive jump frames, with a tracking profile camera.
	sandbox.set_process(false)
	root.size = Vector2i(640, 360)
	for i in 5:
		await physics_frame
	sandbox.player.jump_held = true
	var sheet := Image.create(1920, 720, false, Image.FORMAT_RGBA8)
	var samples := [3, 12, 28, 45, 64, 78]
	var sample_index := 0
	for tick in 80:
		await physics_frame
		var center: Vector3 = sandbox.player.global_position + Vector3.UP * 0.9
		sandbox.camera.position = center + Vector3(3.2, 0.15, 0)
		sandbox.camera.look_at(center)
		sandbox.camera.fov = 62
		if tick == samples[sample_index]:
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			sheet.blit_rect(frame, Rect2i(0, 0, 640, 360), Vector2i((sample_index % 3) * 640, (sample_index / 3) * 360))
			sample_index += 1
			if sample_index == samples.size():
				break
	sheet.save_png("res://tests/kangaroo-jump-sequence.png")
	# The other mount starts beside the player, in the way of this movement.
	sandbox.actors[1].reset_at(Vector3(0,.02,6))
	for side in [-1, 1]:
		sandbox.player.reset_at(Vector3(0,.02,0))
		sandbox.player.view_yaw = 0
		sandbox.player.move_input = Vector2(side,0)
		for frame in 50:
			await physics_frame
		var motion = sandbox.player.visual.motion
		assert(motion.lateral_weight * side > .9, "Strafe animation follows actual lateral velocity")
		assert(motion.rotation.z * side < -.02, "Body leans into lateral travel")
		var target: Vector3 = sandbox.player.global_position + Vector3.UP*.9
		sandbox.camera.position = target + Vector3(2.2,.3,-3)
		sandbox.camera.look_at(target)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/kangaroo-strafe-%d.png" % side)
	sandbox.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
