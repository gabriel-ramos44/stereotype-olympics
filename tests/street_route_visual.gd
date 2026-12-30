extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func capture(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/street-route-" + label + ".png")

func run() -> void:
	root.size = Vector2i(1280, 720)
	var arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.team_size = 3
	root.add_child(arena)
	arena.set_bots_enabled(false)
	arena.traffic.traffic_seed = 1701
	arena.traffic.reset()
	arena.traffic.set_physics_process(false)
	arena.start()
	for point in [{"name": "start", "z": 10.0, "active": 48}, {"name": "grass-median", "z": -2.0, "active": 48}, {"name": "connection", "z": -13.75, "active": 72}, {"name": "second-median", "z": -25.5, "active": 48}, {"name": "finish", "z": -36.7, "active": 24}]:
		for actor in arena.actors:
			actor.reset_at(Vector3(actor.position.x, 0.02, point.z))
			actor.active = true
			actor.visual.rotation.y = PI
			arena.traffic.sync_actor(actor)
		arena.camera.initialized = false
		arena.camera._process(0.01)
		arena.traffic.update_interest()
		print("ROUTE_VISIBLE ", point.name, " active=", arena.traffic.active_vehicle_count)
		assert(arena.traffic.active_vehicle_count >= point.active and arena.traffic.active_vehicle_count <= 96, "Participants and visible road banks remain populated")
		if point.name == "start":
			assert(arena.traffic.active_vehicle_count == 48, "The distant section stays asleep at the start")
		await create_timer(0.25).timeout
		# The OS may have moved focus to another window during setup.
		if not arena.running and not arena.finished:
			arena.start()
		await capture(point.name)
		if point.name == "grass-median":
			var marker_mask = arena.get_node("RunnerMarkerMask")
			var silhouette: Image = marker_mask.viewport.get_texture().get_image()
			var body_pixel: Vector2 = arena.camera.unproject_position(arena.actors[0].global_position + Vector3.UP)
			body_pixel *= Vector2(silhouette.get_size()) / Vector2(root.size)
			assert(silhouette.get_pixelv(Vector2i(body_pixel)).a > 0.5, "Runner silhouette must occlude the overlay")
			assert(silhouette.get_pixel(0, 0).a < 0.01, "The mask background must stay transparent")
			var grass: Node3D = arena.find_child("PlantedMedians", true, false)
			assert(grass.get_child_count() == 2 * arena.section_count and grass.find_children("*", "CollisionObject3D", true, false).is_empty())
			var with_grass := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			grass.hide()
			await process_frame
			await RenderingServer.frame_post_draw
			var without_grass := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			print("GRASS_RENDER extra_draw_calls=", with_grass - without_grass)
			assert(with_grass - without_grass <= 8, "Small grass samples must stay batched")
			grass.show()
		assert(arena.camera.size == 15, "The longer route keeps the close camera")
		for actor in arena.actors:
			assert(root.get_visible_rect().has_point(arena.camera.unproject_position(actor.position + Vector3.UP)), "All six runners remain framed")
	assert(root.get_visible_rect().has_point(arena.camera.unproject_position(Vector3(0, 0.1, arena.FINISH_Z))), "The new finish markers must be visible")
	arena.player.position.z = arena.FINISH_Z - 0.1
	arena.check_finish()
	await capture("result")
	arena.start()
	arena.pause()
	root.size = Vector2i(800, 600)
	await create_timer(0.25).timeout
	await capture("small")
	assert(arena.get_node("RunnerMarkerMask").viewport.size == Vector2i(root.get_visible_rect().size * 0.5))
	assert(root.get_visible_rect().encloses(arena.hud.ready_button.get_global_rect()))
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
