extends SceneTree
const Championship = preload("res://scripts/multiplayer/championship.gd")

var arena: Node3D
var hits := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.section_count = 1
	root.add_child(arena)
	for runner in arena.actors:
		assert(runner.face.pose != null, "Street runners must initialize without India-specific signals")
		assert(runner.face.pose.appearance == runner.appearance)
		assert(runner.face.material == runner.face.pose.material)
	arena.traffic.traffic_seed = 1701
	arena.traffic.reset()
	arena.set_bots_enabled(false)
	assert(not arena.running and arena.traffic.vehicles.size() == 48)
	assert(arena.camera.projection == Camera3D.PROJECTION_ORTHOGONAL)
	var home: Vector3 = arena.player.position
	for x in [-18.0, 18.0]:
		for z in [8.5, 12.5]:
			arena.player.position = Vector3(x, 0.02, z)
			arena.camera.initialized = false
			arena.camera._process(0.01)
			for height in [0.0, 1.7]:
				assert(root.get_visible_rect().has_point(arena.camera.unproject_position(arena.player.position + Vector3.UP * height)), "Runners stay framed at the starting pavement corners")
	arena.player.position = home
	arena.camera.initialized = false
	var car = arena.traffic.vehicles[0]
	var original: Vector3 = car.position
	await frames(5)
	assert(car.position == original, "Traffic waits for Ready")
	arena.start()
	await frames(10)
	assert(car.position.x > original.x, "Traffic actually advances")
	var facing: float = arena.player.view_yaw
	Input.action_press("right")
	await frames(16)
	Input.action_release("right")
	assert(absf(angle_difference(arena.player.view_yaw, facing)) > 0.5, "Movement changes facing")
	var retained: float = arena.player.view_yaw
	await frames(10)
	assert(is_equal_approx(arena.player.view_yaw, retained), "Stopping retains the last direction")
	assert(arena.player.request_push())
	var expected := Basis(Vector3.UP, retained) * Vector3.FORWARD
	assert(arena.player.push_direction.dot(expected) > 0.99, "Push follows movement facing")
	arena.reset_positions()
	await frames(5)
	var target = arena.actors[1]
	target.position = arena.player.position + Vector3.FORWARD * 0.75
	arena.traffic.sync_actor(target)
	await frames(4)
	assert(arena.player.grab.request())
	await frames(15)
	assert(arena.player.grab.target == target, "Street runners can really grab")
	arena.player.grab.release()
	# Force a fast vehicle completely through a stationary runner in a single step.
	arena.reset_positions()
	arena.traffic.set_physics_process(false)
	arena.traffic.lane_changes_enabled = false
	for vehicle in arena.traffic.vehicles:
		vehicle.position.x = -34
		vehicle.speed = 0
	car.position = Vector3(-8, 0.55, 6)
	car.speed = 32
	car.direction = 1
	arena.player.position = Vector3(0, 0.02, 6)
	arena.traffic.sync_actor(arena.player)
	arena.runner_hit.connect(func(_actor): hits += 1)
	arena.traffic.step(0.5)
	assert(hits == 1 and arena.is_crashed(arena.player) and arena.player.position.z < 9, "Swept contact starts a fall at the impact location instead of instantly respawning")
	assert(not arena.finished and arena.player.health == 1, "Traffic is a setback, not elimination")
	assert(arena.hit_protection[arena.player] > 0)
	await frames(80)
	assert(not arena.is_crashed(arena.player) and arena.player.position.z > 9 and arena.player.active, "Respawn happens only after the fall/ground hold")
	# Jump clearance and grazing outside the road lane do not count as impacts.
	assert(not car.hits_segment(Vector3(0, 2, 6), Vector3(0, 2, 6), 0.36, 1.8, Vector3(-8, 0.55, 6), Vector3(8, 0.55, 6)))
	assert(not car.hits_segment(Vector3(0, 0, 9), Vector3(0, 0, 9), 0.36, 1.8, Vector3(-8, 0.55, 6), Vector3(8, 0.55, 6)))
	car.position = Vector3(39, 0.55, 6)
	car.speed = 1
	for other in arena.traffic.vehicles:
		if other != car:
			other.position.x = -24
	arena.traffic.step(0.1)
	assert(car.position.x < -36, "Vehicles recycle beyond the visible street")
	arena.pause()
	var paused: Vector3 = car.position
	await frames(10)
	assert(car.position == paused)
	arena.start()
	arena.actors[1].position = Vector3(2, 0.02, -14)
	arena.check_finish()
	assert(arena.running and arena.arrivals == [1] and not arena.finished, "The race goes on after the first arrival")
	assert(not arena.can_vehicle_hit(arena.actors[1]) and not arena.can_control(arena.actors[1]) and arena.can_control(arena.player))
	await frames(60)
	assert(not arena.actors[1].active and arena.actors[1].collision_layer == 0 and absf(arena.actors[1].position.z - arena.FINISH_Z + arena.REST_DEPTH) < 0.05, "An arrived runner waits out of the way")
	arena.pause()
	var time: float = arena.time_left
	await frames(10)
	assert(arena.time_left == time and time < arena.race_duration, "Pause also stops the clock")
	arena.start()
	assert(not arena.actors[1].active, "Resume keeps an arrived runner waiting")
	arena.player.position.z = -14
	arena.check_finish()
	assert(arena.finished and arena.standings == [1, 0] and not arena.running, "Everyone crossing ends the race")
	var results := Championship.placed(arena.match_report())
	assert(results[0].slot == 1 and results[0].points == 10 and results[1].points == 7)
	assert(results[1].value > results[0].value and results[0].value >= 0.0)
	assert(arena.hud.result.title == "FINISH!" and arena.hud.result.note == "You finished 2nd" and not arena.hud.result.won)
	arena.start()
	assert(arena.arrivals.is_empty() and arena.time_left == arena.race_duration and arena.actors[1].active and arena.actors[1].collision_layer == 2)
	assert(not arena.finished and arena.running and arena.player.position.z > 9, "Result replay resets runners")
	arena.queue_free()
	await frames(3)
	arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.team_size = 3
	arena.section_count = 1
	root.add_child(arena)
	arena.traffic.traffic_seed = 1701
	arena.traffic.reset()
	arena.set_bots_enabled(false)
	arena.start()
	await frames(5)
	assert(arena.actors.size() == 6)
	for i in arena.actors.size():
		for j in range(i + 1, arena.actors.size()):
			assert(arena.actors[i].position.distance_to(arena.actors[j].position) > 1.0, "Six starts have clear body spacing")
	arena.on_vehicle_hit(arena.player)
	assert(not arena.finished)
	# After crossing, the camera finds the leader and clicks pick someone else still racing.
	arena.reset_positions()
	arena.set_bots_enabled(true)
	for bot in arena.bots:
		bot.set_physics_process(false)
	arena.names = {4: "Taylor", 5: "Jordan"}
	arena.set_process(false)
	for i in range(1, 6):
		arena.actors[i].position.z = -i
	arena.switch_watch(1)
	assert(arena.camera.actor == arena.player)
	# Only whoever the camera follows has a ring, also after a rival gets back up.
	var rings := func() -> Array: return range(6).filter(func(i: int): return arena.actors[i].get_node("RunnerMarker").visible)
	assert(rings.call() == [0])
	arena.crashes[arena.actors[2]].begin(Vector3.RIGHT, 8.0)
	arena.crashes[arena.actors[2]].cancel()
	assert(rings.call() == [0])
	arena.arrive(0)
	assert(rings.call() == [0])
	arena.switch_watch(1)
	assert(arena.camera.actor == arena.player, "A late push does not skip the arrival")
	arena._process(5.0)
	assert(arena.camera.actor == arena.actors[5] and arena.hud.caption.label == "Jordan" and rings.call() == [5])
	arena.switch_watch(-1)
	assert(arena.camera.actor == arena.actors[4] and arena.hud.caption.label == "Taylor" and arena.hud.caption.seat == 4)
	assert(rings.call() == [4])
	arena.crashes[arena.actors[4]].begin(Vector3.RIGHT, 8.0)
	assert(rings.call().is_empty())
	arena.crashes[arena.actors[4]].cancel()
	assert(rings.call() == [4])
	arena._process(5.0)
	assert(arena.camera.actor == arena.actors[4], "The chosen runner stays in view")
	arena.arrive(4)
	arena.switch_watch(1)
	assert(arena.camera.actor == arena.actors[1], "Only runners still racing can be picked")
	arena.set_process(true)
	arena.reset_positions()
	assert(arena.camera.actor == arena.player and arena.hud.caption.label.is_empty() and rings.call() == [0])
	arena.actors[2].position.z = -14
	arena.actors[3].position.z = -14.2
	arena.check_finish()
	assert(arena.arrivals == [3, 2] and not arena.finished, "The furthest runner of a tick crossed first")
	arena.actors[5].position.z = -4
	arena.actors[0].position.z = 2
	arena.time_left = 0.0
	arena.check_finish()
	assert(arena.finished and arena.standings.size() == 6 and arena.standings.slice(0, 4) == [3, 2, 5, 0], "The time limit ranks the rest by distance")
	assert(arena.hud.result.title == "TIME'S UP!" and arena.hud.result.note == "You did not finish")
	var points := Championship.placed(arena.match_report())
	assert(points.map(func(entry): return entry.slot).slice(0, 4) == [3, 2, 5, 0])
	assert(points[1].points == 7 and points[2].points == 2 and points[3].points == 1, "Unfinished runners earn half")
	arena.queue_free()
	await frames(3)
	arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.section_count = 1
	root.add_child(arena)
	arena.traffic.traffic_seed = 1701
	arena.traffic.reset()
	arena.start()
	var crossed := false
	for i in 1200:
		await physics_frame
		if arena.arrivals == [1]:
			crossed = true
			break
	assert(crossed and not arena.finished, "A bot must actually navigate the traffic and reach the far sidewalk")
	arena.queue_free()
	await frames(3)
	print("TEST_RESULT: PASS")
	quit()
