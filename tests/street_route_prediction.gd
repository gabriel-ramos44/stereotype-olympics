extends SceneTree
## Compare the bot's optimized route query with the exhaustive sampled sweep.
func _initialize() -> void:
	call_deferred("run")

func exhaustive(stream: Node3D, x: float, start_z: float, end_z: float) -> bool:
	var distance := absf(start_z - end_z)
	var acceleration_time := 5.0 / 18.0
	var duration := distance / 5.0 + acceleration_time
	var samples := ceili(duration / 0.12)
	for vehicle in stream.vehicles:
		var previous_car: Vector3 = vehicle.position
		var previous_runner := Vector3(x, 0, start_z)
		for sample in range(1, samples + 1):
			var t := duration * sample / samples
			var travel := 5.0 * (t - acceleration_time * 0.5)
			if t < acceleration_time:
				travel = 9.0 * t * t
			elif t > duration - acceleration_time:
				travel = distance - 9.0 * pow(duration - t, 2)
			var runner := Vector3(x, 0, start_z - travel)
			var car: Vector3 = stream.predicted_vehicle(vehicle, t)
			if absf(car.x - previous_car.x) < stream.LIMIT and vehicle.hits_segment(previous_runner, runner, 0.48, 1.8, previous_car, car):
				return false
			previous_car = car
			previous_runner = runner
	return true

func run() -> void:
	var arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.section_count = 1
	root.add_child(arena)
	var stream = arena.traffic
	var clear := 0
	var blocked := 0
	for traffic_seed in [1701, 2307, 913]:
		stream.traffic_seed = traffic_seed
		stream.reset()
		# Include a pending merge and a car about to recycle.
		stream.vehicles[1].begin_change(1, stream.LANES[1])
		stream.vehicles[1].change_time = 0.8
		stream.vehicles[0].position.x = stream.LIMIT
		for x in [-36.0, -16.0, -0.48, 0.0, 8.0, 17.0, 36.0]:
			for leg in [Vector2(8, -2), Vector2(-2, -13.5), Vector2(8, 7.8), Vector2(1.5, 1.5), Vector2(-16, -18)]:
				var reference := exhaustive(stream, x, leg.x, leg.y)
				assert(reference == stream.can_cross_route(x, leg.x, leg.y), "Pruning changed a bot crossing decision")
				clear += int(reference)
				blocked += int(not reference)
	assert(clear > 0 and blocked > 0)
	print("ROUTE_QUERIES clear=", clear, " blocked=", blocked)
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
