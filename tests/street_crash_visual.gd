extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func capture(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/street-crash-" + label + ".png")

func run() -> void:
	root.size = Vector2i(1280, 720)
	var arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.section_count = 1
	root.add_child(arena)
	arena.start()
	arena.set_bots_enabled(false)
	# Offline matches pause when the window loses focus, and the car would never arrive.
	arena.set_meta("online", true)
	arena.traffic.set_physics_process(false)
	arena.traffic.lane_changes_enabled = false
	for vehicle in arena.traffic.vehicles:
		vehicle.position.x = -30
		vehicle.speed = 0
	var car = arena.traffic.vehicles[0]
	car.position = Vector3(-5, 0.55, 6)
	car.speed = 16
	car.direction = 1
	arena.player.position = Vector3(0, 0.02, 6)
	arena.traffic.sync_actor(arena.player)
	await create_timer(0.2).timeout
	var head := {"height": 2.0}
	var rig: Skeleton3D = arena.player.push_pose.get_skeleton()
	var bone := rig.find_bone("Head")
	arena.player.push_pose.modification_processed.connect(func(): head["height"] = rig.to_global(rig.get_bone_global_pose(bone).origin).y)
	arena.traffic.set_physics_process(true)
	for i in 60:
		await physics_frame
		if arena.is_crashed(arena.player):
			break
	assert(arena.is_crashed(arena.player), "The test vehicle must actually hit the player")
	await create_timer(0.1).timeout
	await capture("impact")
	await create_timer(0.4).timeout
	await capture("fallen")
	assert(arena.is_crashed(arena.player) and head["height"] < 0.7, "The animated body must be visibly down before respawn")
	assert(arena.player.position.z < 9 and not arena.player.get_node("RunnerMarker").visible)
	await create_timer(0.4).timeout
	await capture("ground-hold")
	assert(arena.is_crashed(arena.player) and head["height"] < 0.7, "The runner stays on the ground instead of playing get-up")
	await create_timer(0.4).timeout
	await capture("respawn")
	assert(not arena.is_crashed(arena.player) and arena.player.position.z > 9 and arena.player.current_clip == "Idle")
	assert(arena.player.get_node("RunnerMarker").visible and arena.player.body_shape.shape.height > 1.7)
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
