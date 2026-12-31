extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	root.size = Vector2i(1280, 720)
	var arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.team_size = 3
	root.add_child(arena)
	arena.set_bots_enabled(false)
	var traffic = arena.traffic
	traffic.set_physics_process(false)
	traffic.traffic_seed = 1701
	traffic.reset()
	assert(arena.section_count == 2 and arena.FINISH_Z == -37 and 10 - arena.FINISH_Z == 47)
	assert(traffic.streams.size() == 2 and traffic.vehicles.size() == 96)
	assert(traffic.active_vehicle_count == 48, "Distant road banks are asleep at the start")
	var distant = traffic.streams[1].vehicles[0]
	var distant_position: Vector3 = distant.position
	var angle: float = distant.wheels.wheels[0].angle
	traffic.step(0.25)
	assert(distant.position == distant_position and distant.wheels.wheels[0].angle == angle and not distant.visible and distant.collision_layer == 0)
	arena.actors[3].position.z = -25.5
	traffic.sync_actor(arena.actors[3])
	traffic.update_interest()
	assert(traffic.active_vehicle_count == 96 and distant.visible and distant.collision_layer == 4, "An off-camera opponent activates their own traffic")
	traffic.step(0.1)
	assert(distant.position != distant_position)
	arena.actors[3].position.z = 10
	traffic.sync_actor(arena.actors[3])
	traffic.update_interest()
	assert(traffic.active_vehicle_count == 48 and not distant.visible)
	# CPU measurements include six registered participants, without rendering.
	for mode in ["start", "connection", "spread"]:
		for i in arena.actors.size():
			arena.actors[i].position.z = -13.75 if mode == "connection" else (-25.5 if mode == "spread" and i > 0 else 10.0)
			traffic.sync_actor(arena.actors[i])
		arena.camera.initialized = false
		arena.camera._process(0.01)
		var start := Time.get_ticks_usec()
		for tick in 180:
			traffic.step(1.0 / 60.0)
		print("ROUTE_CPU ", JSON.stringify({"mode": mode, "active_vehicles": traffic.active_vehicle_count, "mean_ms": (Time.get_ticks_usec() - start) / 180000.0}))
	arena.start()
	traffic.lane_changes_enabled = false
	for vehicle in traffic.vehicles:
		vehicle.position.x = -100
		vehicle.speed = 0
	var victim = arena.actors[3]
	victim.position = Vector3(0, 0.02, -17.5)
	traffic.sync_actor(victim)
	distant.position = Vector3(-8, distant.position.y, -17.5)
	distant.speed = 32
	traffic.step(0.5)
	assert(arena.is_crashed(victim), "Real swept hits work in the second road section, outside the local camera")
	await frames(80)
	assert(not arena.is_crashed(victim) and victim.position.z > 9, "Second-section crashes still finish their fall before respawning")
	arena.reset_positions()
	distant.position.x = 0
	distant.speed = 0
	distant.cruise_speed = 0
	victim.position = Vector3(0, 0.02, -25.5)
	# Active sections already observed the approach; only the dormant stream is stale.
	traffic.streams[0].sync_actor(victim)
	traffic.step(1.0 / 60.0)
	assert(not arena.is_crashed(victim), "Waking a distant stream must not hit a runner through an obsolete position")
	arena.reset_positions()
	arena.player.position.z = -14
	traffic.sync_actor(arena.player)
	arena.check_finish()
	assert(not arena.finished, "The old finish is now an intermediate safe sidewalk")
	arena.player.position.z = -34
	arena.camera.initialized = false
	arena.camera._process(1.0)
	assert(arena.camera.focus.z < -30, "The camera follows the longer route")
	arena.actors[1].position.z = -37.1
	arena.check_finish()
	assert(arena.arrivals == [1] and not arena.finished, "The new far sidewalk counts as the arrival")
	arena.time_left = 0.0
	arena.check_finish()
	assert(arena.finished and arena.standings[0] == 1)
	arena.start()
	assert(not arena.finished and arena.player.position.z == 10 and traffic.active_vehicle_count == 48)
	arena.pause()
	var paused: Vector3 = traffic.streams[0].vehicles[0].position
	await frames(4)
	assert(traffic.streams[0].vehicles[0].position == paused)
	arena.queue_free()
	await frames(2)
	# Accelerate wall-clock testing while requiring a real bot to cross all four banks.
	Engine.time_scale = 4.0
	arena = load("res://scenes/street_crossing.tscn").instantiate()
	root.add_child(arena)
	arena.traffic.traffic_seed = 1701
	arena.traffic.reset()
	arena.start()
	var crossed := false
	for tick in 2400:
		await physics_frame
		if arena.arrivals == [1]:
			crossed = true
			break
	assert(crossed and not arena.finished, "A bot must complete the full 47m route through real traffic")
	arena.queue_free()
	Engine.time_scale = 1.0
	await frames(2)
	print("TEST_RESULT: PASS")
	quit()
