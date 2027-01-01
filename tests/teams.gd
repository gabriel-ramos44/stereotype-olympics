extends SceneTree
## Free-for-all rules of the India match.
const Championship = preload("res://scripts/multiplayer/championship.gd")
func _initialize():
	call_deferred("run")
func create_match(count := 6, vacant := [], slot := 0):
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.countdown_seconds = 0
	arena.participant_count = count
	arena.set_meta("local_slot", slot)
	if not vacant.is_empty():
		arena.set_meta("online", true)
	root.add_child(arena)
	for actor in arena.actors:
		actor.set_physics_process(false)
	# The same preparation as network_match.gd.
	for index in vacant:
		var seat = arena.actors[index]
		seat.set_meta("vacant", true)
		seat.hide()
		seat.collision_layer = 0
		seat.collision_mask = 0
		seat.health = 0
	return arena
func eliminate(actor, source = null):
	while actor.health > 0:
		actor.take_hit(false, source)
func close(arena):
	arena.queue_free()
	await create_timer(0.2).timeout
func check_roster():
	var arena = create_match()
	await create_timer(0.3).timeout
	assert(arena.actors.size() == 6 and arena.living_actors().size() == 6)
	var sides := {}
	for actor in arena.actors:
		sides[actor.team_id] = true
		var look: String = "india15" if arena.actors.find(actor) % 2 == 1 else "indiawhite15"
		assert(actor.appearance == load("res://assets/characters/appearances/%s.res" % look))
		assert(actor.skeleton.get_node("Body").material_override == actor.face.material)
		if actor != arena.player:
			assert(actor.face.material != arena.player.face.material)
		var ahead: Vector3 = actor.visual.basis.z.normalized()
		assert(ahead.dot((-actor.position * Vector3(1, 0, 1)).normalized()) > 0.99, "Everybody starts facing the middle")
	assert(sides.size() == 6)
	var hunters := {}
	for round in 3:
		hunters.clear()
		for actor in arena.actors:
			if actor.is_player:
				continue
			actor.ai_controller.target_timer = 0.0
			actor.ai_controller.tick(actor, 0.1)
			var target = actor.ai_controller.target_actor
			assert(target != null and target != actor)
			hunters[target] = hunters.get(target, 0) + 1
	assert(hunters.size() >= 3 and hunters.get(arena.player, 0) <= 2, "Bots must spread their targets")
	# Every living participant keeps supplies away and counts for their distance.
	var director = arena.get_node("AmmoDirector")
	director.set_physics_process(false)
	for pickup in arena.pickups:
		pickup.display.hide()
	var at: Vector3 = arena.environment_builder.get_ammo_positions()[0]
	arena.actors[4].position = at
	assert(not director.safe(at, arena.pickups[0]))
	var costs: Array = arena.actors.map(func(actor): return director.route_costs(actor.position)[director.walkable_cell(at)])
	assert(director.access_gap(at, arena.actors.map(func(actor): return director.walkable_cell(actor.position))) == costs.max() - costs.min())
	await close(arena)
	print("PASS: six sides facing the middle, spread targets and fair supplies")
func check_scoring():
	var arena = create_match()
	await create_timer(0.2).timeout
	arena.get_node("AmmoDirector").set_physics_process(false)
	var thrower = arena.actors[1]
	var target = arena.actors[3]
	thrower.position = Vector3(-4, 0.01, -12)
	target.position = Vector3(4, 0.01, -12)
	arena.actors[2].position = Vector3(14, 0.01, 6)
	arena.actors[4].position = Vector3(14, 0.01, -6)
	arena.spawn_projectile(Vector3(-4, 1.5, -12), Vector3(24, 0, 0), thrower)
	await create_timer(0.9).timeout
	assert(thrower.health == 3, "The projectile leaves its own thrower")
	assert(target.health == 2 and arena.scores == [0, 1, 0, 0, 0, 0], "Bots score against each other")
	thrower.receive_projectile(thrower.position + Vector3.UP, thrower)
	assert(thrower.health == 3 and arena.scores[1] == 1)
	thrower.take_hit(false, thrower)
	thrower.take_hit()
	assert(thrower.health == 1 and arena.scores[1] == 1, "Self damage never scores")
	eliminate(target, thrower)
	assert(arena.scores == [0, 4, 0, 0, 0, 0], "Three hearts and the elimination")
	assert(target.collision_layer == 0 and arena.select_target(thrower) != target)
	# Eliminated in the air, still reaches the ground.
	target.position.y = 2.0
	target.velocity = Vector3.ZERO
	target.move_and_slide()
	target.set_physics_process(true)
	await create_timer(0.8).timeout
	assert(target.position.y < 0.1 and target.position.y > -0.1)
	# The local elimination does not end the match. The camera finds someone alive.
	eliminate(arena.player, arena.actors[2])
	assert(not arena.finished and arena.scores[2] == 4)
	await create_timer(0.1).timeout
	assert(not arena.hud.crosshair.visible and arena.watched == arena.player and arena.hud.status.visible)
	arena.switch_watch(1)
	assert(arena.watched == arena.player, "A late throw does not skip the fall")
	await create_timer(arena.WATCH_AFTER + arena.WATCH_TRAVEL + 0.2).timeout
	var followed = arena.watched
	assert(followed == arena.actors[2], "Watch whoever took the last heart")
	assert(followed.health > 0 and not arena.hud.status.visible and arena.hud.clock.visible)
	assert(arena.camera.position.distance_to(followed.position) < 7.0)
	# Alive: 1, 2, 4 and 5. Both directions go around and skip the eliminated.
	var seen := []
	for step in [1, 1, 1, 1, -1, 1]:
		arena.switch_watch(step)
		seen.append(arena.actors.find(arena.watched))
	assert(seen == [4, 5, 1, 2, 1, 2] and arena.hud.caption.label.is_empty())
	eliminate(followed)
	await create_timer(arena.WATCH_AFTER + 0.2).timeout
	assert(arena.watched.health > 0 and arena.watched != followed)
	var last = arena.living_actors()[0]
	for actor in arena.living_actors().slice(1):
		assert(not arena.finished)
		eliminate(actor)
	assert(arena.finished)
	var bonus: int = {1: 4, 2: 4}.get(arena.actors.find(last), 0) + 2
	assert(arena.scores[arena.actors.find(last)] == bonus, "The last one standing earns two")
	var before: Array = arena.scores.duplicate()
	last.take_hit(false, thrower)
	assert(arena.scores == before and last.health > 0, "Nothing scores after the end")
	var report: Array = arena.match_report()
	assert(report.size() == 6 and report[0].share == 0.0 and report[arena.actors.find(last)].order[1] == float(arena.round_duration))
	assert(arena.hud.result.title == "NICE TRY!" and arena.hud.result.note.ends_with("\n0 points"))
	await close(arena)
	print("PASS: thrower scoring, self damage, elimination, spectating and last one standing")
func check_clock():
	var arena = create_match(4)
	await create_timer(0.1).timeout
	arena.actors[1].take_hit(false, arena.player)
	arena.actors[1].take_hit(false, arena.player)
	arena.player.take_hit(false, arena.actors[2])
	arena.time_left = 0.05
	await create_timer(0.3).timeout
	assert(arena.finished and arena.scores == [2, 0, 1, 0], "No last-standing points with several alive")
	assert(arena.hud.result.title == "VICTORY!" and arena.hud.result.note == "You finished 1st\n2 points")
	assert(arena.player.current_clip == "Celebration" and arena.actors[3].current_clip == "Idle")
	var placed: Array = Championship.placed(arena.match_report())
	assert(placed.map(func(entry): return entry.place) == [1, 2, 3, 3], "Same score and survival is a tie")
	assert(placed.map(func(entry): return entry.points) == [10, 7, 0, 0], "Zero earns nothing")
	await close(arena)
	# The one eliminated later goes ahead with the same score.
	arena = create_match(4)
	await create_timer(0.1).timeout
	arena.actors[3].take_hit(false, arena.actors[1])
	arena.actors[3].take_hit(false, arena.actors[2])
	eliminate(arena.actors[1])
	await create_timer(0.3).timeout
	eliminate(arena.actors[2])
	arena.end_round()
	assert(Championship.place_of(arena.match_report(), 2) == 1 and Championship.place_of(arena.match_report(), 1) == 2)
	assert(arena.hud.result.title == "NICE TRY!")
	await close(arena)
	arena = create_match(3)
	arena.end_round()
	assert(arena.hud.result.title == "NICE TRY!" and arena.hud.result.note == "Nobody scored")
	await close(arena)
	print("PASS: time limit, ties, survival tie-break and a round without points")
func check_online():
	var authority = create_match(6, [1, 2, 4], 3)
	await create_timer(0.1).timeout
	assert(authority.player == authority.actors[3] and is_equal_approx(authority.yaw, authority.environment_builder.get_spawn_yaw(3)))
	assert(authority.living_actors().size() == 3 and not authority.finished)
	for actor in authority.living_actors():
		assert(not authority.select_target(actor).has_meta("vacant"))
	eliminate(authority.actors[0], authority.actors[5])
	assert(not authority.finished)
	var running: Dictionary = bytes_to_var(var_to_bytes(authority.match_state()))
	eliminate(authority.actors[5], authority.actors[3])
	assert(authority.finished, "Vacant seats cannot hold the match open")
	assert(authority.scores == [0, 0, 0, 6, 0, 4])
	assert(authority.match_report().map(func(entry): return entry.slot) == [0, 3, 5])
	var final: Dictionary = bytes_to_var(var_to_bytes(authority.match_state()))
	var expected: Array = authority.match_report()
	await close(authority)
	var replica = create_match(6, [1, 2, 4], 5)
	replica.clock_replica = true
	replica.names = {0: "Gabriel", 3: "Ana", 5: "Joao"}
	await create_timer(0.1).timeout
	replica.time_left = 0.0
	replica.apply_match_state(running)
	await create_timer(0.1).timeout
	assert(not replica.finished and replica.scores[5] == 4, "Only the server ends the match")
	assert(replica.beaten_by[0] == 5, "The server tells who won each fight")
	# Replicas only receive the health.
	replica.actors[0].health = 0
	replica.player.health = 0
	await create_timer(replica.WATCH_AFTER + 0.2).timeout
	assert(replica.watched == replica.actors[3] and replica.hud.caption.label == "Ana")
	replica.apply_match_state(final)
	replica.finish_replica()
	assert(replica.finished and replica.match_report() == expected)
	assert(replica.hud.result.title == "NICE TRY!" and replica.hud.result.note == "You finished 2nd\n4 points")
	await close(replica)
	print("PASS: seats 0, 3 and 5 finish without the vacant ones, and a replica shows the result")
func run():
	await check_roster()
	await check_scoring()
	await check_clock()
	await check_online()
	print("TEST_RESULT: PASS")
	quit(0)
