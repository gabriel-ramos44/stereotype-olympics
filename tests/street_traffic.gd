extends SceneTree

var arena: Node3D
var hits := 0

func _initialize() -> void:
	call_deferred("run")

func park() -> void:
	for vehicle in arena.traffic.vehicles:
		vehicle.position.x = -100
		vehicle.speed = 0
		vehicle.cruise_speed = 0
		vehicle.decision_time = 999
		vehicle.change_target = -1

func run() -> void:
	arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.section_count = 1
	root.add_child(arena)
	arena.start()
	arena.set_bots_enabled(false)
	arena.traffic.set_physics_process(false)
	var traffic = arena.traffic
	traffic.traffic_seed = 1701
	traffic.reset()
	var fixed_positions := []
	var fixed_speeds := []
	for vehicle in traffic.vehicles:
		fixed_positions.append(vehicle.position)
		fixed_speeds.append(vehicle.cruise_speed)
	traffic.reset()
	for i in traffic.vehicles.size():
		assert(traffic.vehicles[i].position == fixed_positions[i] and traffic.vehicles[i].cruise_speed == fixed_speeds[i], "A fixed seed reproduces the round")
	traffic.traffic_seed = 0
	traffic.reset()
	var first_random_seed: int = traffic.round_seed
	var random_position: Vector3 = traffic.vehicles[0].position
	traffic.reset()
	assert(traffic.round_seed != first_random_seed and traffic.vehicles[0].position != random_position, "New rounds randomize traffic")
	traffic.traffic_seed = 1701
	traffic.reset()
	var bikes := []
	for vehicle in traffic.vehicles:
		if vehicle.motorcycle:
			bikes.append(vehicle)
	assert(traffic.vehicles.size() == 48 and bikes.size() == 24)
	assert(bikes[0].dimensions.z < 0.5 and bikes[0].speed > 11)
	park()
	var car = traffic.vehicles[0]
	car.position = Vector3(-15, 0.55, 6)
	car.speed = 7
	car.cruise_speed = 7
	assert(traffic.lane_changes.can_change(car, 1), "A free same-flow lane can be selected")
	var obstruction = traffic.vehicles[4]
	obstruction.position = Vector3(-10, 0.55, 3)
	assert(not traffic.lane_changes.can_change(car, 1), "An occupied target lane rejects the merge")
	obstruction.position.x = -100
	bikes[0].position = Vector3(-7.5, 0.5, 4.5)
	assert(not traffic.lane_changes.can_change(car, 1), "A motorcycle in the crossing path rejects the merge")
	bikes[0].position.x = -100
	car.lane = 2
	car.position.z = 0
	assert(not traffic.lane_changes.can_change(car, 3), "Cars cannot cross the median into oncoming lanes")
	car.lane = 0
	car.position.z = 6
	var changes := [0, 0]
	car.lane_change_started.connect(func(_to): changes[0] += 1)
	car.lane_change_completed.connect(func(_from, _to): changes[1] += 1)
	car.decision_time = 0
	traffic.step(0.02)
	assert(changes[0] == 1 and car.change_target == 1, "A real maneuver selects the target lane")
	traffic.step(0.35)
	assert(is_equal_approx(car.position.z, 6.0), "Preparation preserves the existing delay before moving sideways")
	traffic.step(0.5)
	assert(car.position.z < 6 and car.position.z > 3, "Lane change actually moves the car laterally")
	assert(car.model.basis.z.normalized().z < -0.1, "The car must steer toward the adjacent lane instead of sliding sideways")
	var paused_position: Vector3 = car.position
	var paused_time: float = car.change_time
	arena.pause()
	traffic.set_physics_process(true)
	await create_timer(0.12).timeout
	assert(car.position == paused_position and car.change_time == paused_time, "Pause freezes the merge clock")
	traffic.set_physics_process(false)
	arena.start()
	traffic.step(0.9)
	assert(changes[1] == 1 and car.lane == 1 and is_equal_approx(car.position.z, 3.0))
	traffic.step(0.4)
	assert(car.model.basis.z.normalized().dot(Vector3.RIGHT) > 0.999, "The car straightens after the merge")
	# Diagonal movement and fast motorcycles both keep continuous runner contact.
	arena.reset_positions()
	park()
	car.position = Vector3(-6, 0.55, 6)
	car.speed = 12
	car.cruise_speed = 12
	car.begin_change(1, 3)
	car.change_time = car.PREPARATION_TIME
	arena.player.position = Vector3(0, 0.02, 4.5)
	traffic.sync_actor(arena.player)
	arena.runner_hit.connect(func(_actor): hits += 1)
	traffic.step(0.8)
	assert(hits == 1 and arena.is_crashed(arena.player) and arena.player.position.z < 9, "A diagonally merging car starts a fall at contact")
	arena.reset_positions()
	park()
	var bike = bikes[0]
	bike.position = Vector3(-4, 0.5, 4.5)
	bike.speed = 40
	bike.cruise_speed = 40
	arena.player.position = Vector3(0, 0.02, 4.5)
	traffic.sync_actor(arena.player)
	traffic.step(0.2)
	assert(hits == 2 and arena.is_crashed(arena.player) and arena.player.position.z < 9, "A fast motorcycle must start a fall without tunneling")
	bike.position.x = -4
	assert(not traffic.can_cross(0, 0, 0.5), "Motorcycles are included in crossing safety queries")
	arena.reset_positions()
	for vehicle in traffic.vehicles:
		assert(is_equal_approx(vehicle.position.z, vehicle.initial_z) and vehicle.change_target == -1)
	park()
	car.position = Vector3(39, 0.55, 6)
	obstruction.position = Vector3(-37.8, 0.55, 6)
	traffic.wrap_vehicle(car, -37.8)
	assert(car.position.x > 36 and car.speed == 0, "Reentry waits outside the view when the spawn lane is occupied")
	obstruction.position.x = -20
	traffic.wrap_vehicle(car, -37.8)
	assert(car.position.x < -36, "Traffic reenters when spacing is available")
	arena.queue_free()
	await process_frame
	# Inspect thirty seconds of normal traffic, including simultaneous maneuvers.
	arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.section_count = 1
	root.add_child(arena)
	arena.start()
	arena.set_bots_enabled(false)
	arena.traffic.set_physics_process(false)
	for actor in arena.actors:
		actor.active = false
	var completed := [0]
	for vehicle in arena.traffic.vehicles:
		vehicle.lane_change_completed.connect(func(_from, _to): completed[0] += 1)
	for seed_value in [1701, 42, 99]:
		arena.traffic.traffic_seed = seed_value
		arena.traffic.reset()
		completed[0] = 0
		for tick in 750:
			arena.traffic.step(0.04)
			for i in arena.traffic.vehicles.size():
				var first = arena.traffic.vehicles[i]
				if absf(first.position.x) > 22:
					continue
				for j in range(i + 1, arena.traffic.vehicles.size()):
					var second = arena.traffic.vehicles[j]
					var half: Vector3 = (first.dimensions + second.dimensions) * 0.5
					assert(absf(first.position.x - second.position.x) >= half.x - 0.02 or absf(first.position.z - second.position.z) >= half.z - 0.02, "Normal traffic cannot overlap: seed=%s tick=%s vehicles=%s/%s positions=%s/%s speeds=%s/%s targets=%s/%s" % [seed_value, tick, i, j, first.position, second.position, first.speed, second.speed, first.change_target, second.change_target])
		assert(completed[0] > 2, "Normal scheduled traffic must complete several real lane changes")
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
