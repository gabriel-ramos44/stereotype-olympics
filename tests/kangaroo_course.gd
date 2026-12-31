extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var arena = load("res://scenes/kangaroo_course.tscn").instantiate()
	arena.countdown_seconds = 0
	arena.capture_mouse = false
	arena.show_riders = false
	arena.team_size = 3
	root.add_child(arena)
	await frames(8)
	assert(arena.actors.size() == 6)
	for actor in arena.actors:
		assert(actor.is_on_floor(), "Every participant starts on the launch platform")
		for other in arena.actors:
			if other != actor:
				assert(actor.position.distance_to(other.position) > 1, "Participant starts do not overlap")
	var actor = arena.player
	var route: Array[Node] = arena.get_node("Course/Route").get_children()
	assert(route.size() == 41)
	var branch: Array[Node] = arena.get_node("Course/InnerRoute").get_children()
	assert(branch.size() == 5)
	branch.push_front(route[16])
	branch.append(route[24])
	actor.reset_at(Vector3(0, -6, 0))
	await frames(40)
	assert(actor.is_on_floor() and actor.position.distance_to(arena.participant_start(0)) < 0.1)
	# Flying over the deck must not activate it.
	actor.reset_at(route[24].global_position + Vector3.UP * 2)
	await frames(1)
	assert(not arena.checkpoints.has(actor))
	await frames(60)
	assert(arena.checkpoints.has(actor), "Landing activates the checkpoint")
	assert(not arena.checkpoints.has(arena.actors[1]), "Progress belongs to each participant")
	await verify_jumps(actor, branch)
	actor.reset_at(Vector3(0, -6, 0))
	await frames(40)
	assert(actor.is_on_floor() and actor.global_position.distance_to(route[24].global_position) < 0.1)
	assert(is_equal_approx(arena.yaw, -PI * 0.5), "Respawn faces the U gates")
	assert(actor.velocity.length() < 0.01)
	await verify_jumps(actor, route)
	await frames(2)
	assert(arena.race.progress[0] == .5)
	route.reverse()
	branch.reverse()
	await verify_jumps(actor, branch)
	await verify_jumps(actor, route)
	await frames(2)
	assert(arena.race.progress[0] == 1.)
	arena.reset()
	await frames(8)
	assert(arena.checkpoints.is_empty(), "Manual restart clears progress")
	assert(actor.is_on_floor() and actor.position.distance_to(arena.participant_start(0)) < 0.1)
	arena.queue_free()
	await frames(2)
	print("TEST_RESULT: PASS")
	quit()

func verify_jumps(actor, route: Array[Node]) -> void:
	var settings = actor.settings
	var gravity: float = settings.gravity * settings.METERS_PER_UNIT
	var impulse: float = settings.jump_speed * settings.METERS_PER_UNIT
	for i in range(1, route.size()):
		actor.reset_at(route[i - 1].global_position)
		await frames(5)
		assert(actor.is_on_floor(), "Takeoff platform supports the standing hull")
		var delta_position: Vector3 = route[i].global_position - actor.global_position
		var duration := (impulse + sqrt(impulse * impulse - 2 * gravity * delta_position.y)) / gravity
		var horizontal := Vector3(delta_position.x, 0, delta_position.z) / duration
		assert(horizontal.length() <= settings.speed_limit, "Every jump fits the arcade speed cap")
		actor.velocity = horizontal
		actor.jump_held = true
		await frames(2)
		actor.jump_held = false
		assert(not actor.is_on_floor(), "A real jump leaves the takeoff platform")
		for tick in 110:
			await frames(1)
			if actor.is_on_floor():
				break
		assert(actor.is_on_floor(), "Jump %d lands on physical geometry" % i)
		assert(actor.global_position.distance_to(route[i].global_position) < 0.65, "Jump %d reaches the intended next platform" % i)
		if i % 8 == 0:
			print("Verified section ", i / 8)
