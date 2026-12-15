extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func capture(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/street-" + label + ".png")

func run() -> void:
	root.size = Vector2i(1280, 720)
	var arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.section_count = 1
	root.add_child(arena)
	arena.traffic.traffic_seed = 1701
	arena.traffic.reset()
	arena.set_bots_enabled(false)
	for vehicle in arena.traffic.vehicles:
		var model: Node3D = vehicle.get_node("VehicleModel")
		var box: AABB = preload("res://scripts/minigames/street/street_vehicle_models.gd").measure(model, Transform3D.IDENTITY)
		assert(box.size.is_equal_approx(vehicle.dimensions), "Vehicle collider must match the rendered model bounds")
		assert(absf(box.position.y + vehicle.position.y - 0.05) < 0.001, "Wheels must sit on the road")
		assert(model.basis.z.normalized().dot(Vector3.RIGHT * vehicle.direction) > 0.99, "Model front must follow its traffic direction")
	await create_timer(0.5).timeout
	await capture("help")
	arena.start()
	await create_timer(0.3).timeout
	await capture("start")
	var contact := {"gap": 0.0}
	var rig: Skeleton3D = arena.player.push_pose.get_skeleton()
	arena.player.push_pose.modification_processed.connect(func():
		if not arena.player.grab.is_holding():
			return
		var gap := 0.0
		for side in ["Right", "Left"]:
			var wrist := rig.to_global(rig.get_bone_global_pose(rig.find_bone(side + "Hand")).origin)
			var knuckle := rig.to_global(rig.get_bone_global_pose(rig.find_bone(side + "HandIndex1")).origin)
			var goal: Vector3 = arena.player.grab.contact_point(arena.player.grab.target, -1.0 if side == "Right" else 1.0)
			gap = maxf(gap, wrist.lerp(knuckle, 0.5).distance_to(goal))
		contact["gap"] = gap)
	var target = arena.actors[1]
	target.position = arena.player.position + Vector3.FORWARD * 1.05
	arena.traffic.sync_actor(target)
	await create_timer(0.1).timeout
	var grab := InputEventMouseButton.new()
	grab.button_index = MOUSE_BUTTON_RIGHT
	grab.pressed = true
	arena._unhandled_input(grab)
	await create_timer(0.35).timeout
	assert(arena.player.grab.target == target)
	await capture("assisted-grab")
	assert(contact["gap"] < 0.05, "Assisted acquisition must still bring both palms onto the torso")
	var victim_before: Vector3 = target.position
	Input.action_press("back")
	await create_timer(0.35).timeout
	Input.action_release("back")
	assert(arena.player.grab.is_holding() and target.position.distance_to(victim_before) > 0.2)
	await capture("pulling")
	assert(contact["gap"] < 0.05, "Pulling must retain visible hand contact")
	grab.pressed = false
	arena._unhandled_input(grab)
	arena.reset_positions()
	await create_timer(0.2).timeout
	target.position = arena.player.position + Vector3(0.7, 0.02, -0.75)
	arena.traffic.sync_actor(target)
	await create_timer(0.1).timeout
	assert(arena.request_street_push(arena.player))
	await create_timer(0.09).timeout
	await capture("shove-windup")
	await create_timer(0.07).timeout
	assert(target.stagger_time > 0 or target.knockdown_time > 0)
	await capture("shove-contact")
	arena.reset_positions()
	await create_timer(0.2).timeout
	var before: Vector3 = arena.player.position
	var angle: Vector3 = arena.camera.rotation
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(500, -200)
	arena._unhandled_input(mouse)
	Input.action_press("forward")
	await create_timer(0.6).timeout
	Input.action_release("forward")
	var before_screen: Vector2 = arena.camera.unproject_position(before)
	var after_screen: Vector2 = arena.camera.unproject_position(arena.player.position)
	assert(after_screen.y < before_screen.y - 10 and absf(after_screen.x - before_screen.x) < 5, "W moves toward the screen top")
	assert(arena.camera.rotation.is_equal_approx(angle), "Mouse and follow never rotate the isometric camera")
	await capture("walking")
	arena.player.position = Vector3(0, 0.02, -2)
	arena.player.velocity = Vector3.ZERO
	arena.traffic.sync_actor(arena.player)
	await create_timer(0.4).timeout
	await capture("median")
	await create_timer(1.0).timeout
	await capture("chaotic-traffic")
	arena.player.position = Vector3(0, 0.02, -14)
	arena.traffic.sync_actor(arena.player)
	arena.check_finish()
	await create_timer(0.3).timeout
	assert(arena.finished and arena.hud.overlay.visible)
	await capture("result")
	arena.start()
	arena.pause()
	root.size = Vector2i(800, 600)
	await create_timer(0.3).timeout
	await capture("small")
	assert(root.get_visible_rect().encloses(arena.hud.ready_button.get_global_rect()))
	arena.queue_free()
	await process_frame
	arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.team_size = 3
	arena.section_count = 1
	root.add_child(arena)
	arena.traffic.traffic_seed = 1701
	arena.traffic.reset()
	arena.set_bots_enabled(false)
	arena.start()
	await create_timer(0.3).timeout
	for actor in arena.actors:
		var projected: Vector2 = arena.camera.unproject_position(actor.position + Vector3.UP)
		assert(root.get_visible_rect().has_point(projected), "Six runners must fit the starting view")
	await capture("teams")
	# Isolate steering in both traffic directions for visual inspection.
	arena.traffic.set_physics_process(false)
	arena.traffic.lane_changes_enabled = false
	for vehicle in arena.traffic.vehicles:
		vehicle.position.x = 100
	var right_car = arena.traffic.vehicles[0]
	var left_car = arena.traffic.vehicles[12]
	right_car.position = Vector3(-5, right_car.position.y, 3)
	left_car.position = Vector3(5, left_car.position.y, -7)
	right_car.begin_change(2, 0)
	left_car.begin_change(3, -4)
	arena.traffic.step(0.95)
	arena.player.position = Vector3(0, 0.02, -2)
	arena.player.velocity = Vector3.ZERO
	await create_timer(0.4).timeout
	await capture("lane-steering")
	root.size = Vector2i(1280, 720)
	arena.camera.set_process(false)
	arena.camera.size = 5.0
	arena.camera.position = right_car.position + Vector3(4, 3, 4)
	arena.camera.look_at(right_car.position + Vector3.UP * 0.5)
	await capture("wheels-steering")
	var scooter = arena.traffic.vehicles[24]
	scooter.position = right_car.position + Vector3(0, scooter.position.y - right_car.position.y, -3)
	arena.camera.position = scooter.position + Vector3(3, 2.2, 3)
	arena.camera.size = 3.5
	arena.camera.look_at(scooter.position + Vector3.UP * 0.5)
	await capture("scooter-rider")
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
