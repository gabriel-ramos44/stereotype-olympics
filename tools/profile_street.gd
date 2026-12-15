extends SceneTree
## Headless, seeded traffic CPU benchmark. This does not measure rendering/FPS.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.team_size = 3
	root.add_child(arena)
	arena.set_bots_enabled(false)
	arena.traffic.set_physics_process(false)
	arena.traffic.traffic_seed = 1701
	arena.traffic.reset()
	arena.start()
	for actor in arena.actors:
		actor.position.z = -13.75
		arena.traffic.sync_actor(actor)
	arena.camera.initialized = false
	arena.camera._process(0.01)
	var trace := PackedByteArray()
	var samples := PackedFloat64Array()
	for tick in 600:
		var start := Time.get_ticks_usec()
		arena.traffic.step(1.0 / 60.0)
		samples.append((Time.get_ticks_usec() - start) / 1000.0)
		if tick % 30 == 0:
			for vehicle in arena.traffic.vehicles:
				trace.append_array(var_to_bytes([vehicle.position, vehicle.speed, vehicle.lane, vehicle.change_time, vehicle.model.rotation, vehicle.wheels.wheels[0].angle]))
	var total := 0.0
	for sample in samples:
		total += sample
	samples.sort()
	print("TRAFFIC_TRACE ", trace.hex_encode().sha256_text())
	print("TRAFFIC_CPU ", JSON.stringify({"mean_ms": total / samples.size(), "p95_ms": samples[570], "max_ms": samples[-1], "vehicles": arena.traffic.vehicles.size(), "seed": 1701}))
	arena.queue_free()
	await process_frame
	quit()
