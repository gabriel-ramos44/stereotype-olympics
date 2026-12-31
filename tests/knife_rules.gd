extends SceneTree
## Points, time limit and camera of the knives, from one to six fighters.
const Championship = preload("res://scripts/multiplayer/championship.gd")

func _initialize() -> void:
	call_deferred("run")

func open(count: int) -> Node3D:
	var arena: Node3D = load("res://scenes/knife_step.tscn").instantiate()
	arena.participant_count = count
	root.add_child(arena)
	arena.set_process_unhandled_input(false)
	arena.play()
	arena.set_physics_process(false)
	return arena

func entry_of(arena: Node3D, slot: int) -> Dictionary:
	for entry in Championship.placed(arena.match_report()):
		if entry.slot == slot:
			return entry
	return {}

func run() -> void:
	var arena := open(6)
	await physics_frame
	assert(arena.scores == [0, 0, 0, 0, 0, 0] and arena.time_left == 180.0)
	assert(arena.match_report().all(func(entry): return entry.value == 0 and entry.share == 0.0))
	# Fighters look at each other, so there is no bonus from behind.
	var a: CharacterBody3D = arena.actors[1]
	var b: CharacterBody3D = arena.actors[2]
	a.restart(Vector3(0, 0, 1), 0)
	b.restart(Vector3.ZERO, PI)
	arena.hit(a, b)
	assert(arena.scores[1] == 1 and b.life == 4)
	a.heavy = true
	arena.hit(a, b)
	assert(arena.scores[1] == 3 and b.life == 2)
	# A blow stronger than the life left only scores what it took.
	b.life = 1
	arena.time_left = 170.0
	arena.hit(a, b)
	assert(b.life == 0 and arena.scores[1] == 3 + 1 + arena.KNOCKOUT_POINTS)
	assert(is_equal_approx(arena.survival[2], 10.0) and arena.running)
	arena.hit(a, b)
	assert(arena.scores[1] == 6, "A fallen fighter gives no more points")
	var hurt: CharacterBody3D = arena.actors[3]
	arena.hit(hurt, hurt)
	assert(arena.scores[3] == 0 and hurt.life < 5, "Self damage never scores")
	# The local player goes out: the others play on and the camera follows them.
	arena.player.life = 1
	arena.time_left = 160.0
	arena.hit(a, arena.player)
	assert(arena.running and not arena.finished and arena.overview.current and arena.overview.subject == arena.player)
	arena.switch_watch(1)
	assert(arena.overview.subject == arena.player and not arena.match_hud.watching, "A late attack does not skip the fall")
	arena._process(5.0)
	assert(arena.overview.subject == a, "Watch whoever knocked the player out")
	# Alive: 1, 3, 4 and 5. Both directions go around and skip the fallen.
	var seen := []
	for step in [1, 1, 1, 1, -1]:
		arena.switch_watch(step)
		seen.append(arena.overview.subject.team_id)
	assert(seen == [3, 4, 5, 1, 5] and arena.match_hud.watching)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		arena._unhandled_input(click)
		assert(arena.overview.subject == a and arena.player.cut_time < 0)
	arena.overview.watch(a)
	a.life = 1
	arena.hit(arena.actors[4], a)
	arena._process(5.0)
	assert(arena.overview.subject == arena.actors[4])
	# Time runs out with several alive: nobody gets the last standing points.
	var before: Array = arena.scores.duplicate()
	arena.time_left = 0.001
	arena._physics_process(1.0 / 60)
	assert(arena.finished and not arena.running and arena.living().size() == 3)
	assert(arena.scores == before)
	assert(entry_of(arena, 1).place == 1 and entry_of(arena, 1).points == 10)
	# Slots 3 and 5 survived without scoring: tied, ahead of the fallen, without points.
	assert(entry_of(arena, 3).place == entry_of(arena, 5).place and entry_of(arena, 3).points == 0)
	assert(entry_of(arena, 0).place > entry_of(arena, 3).place and entry_of(arena, 2).place > entry_of(arena, 0).place)
	arena.show_menu()
	assert(arena.result.title == "TIME'S UP!" and not arena.result.won and arena.result.note.begins_with("You finished 5th"))
	arena.play()
	assert(arena.scores == [0, 0, 0, 0, 0, 0] and arena.time_left == 180.0 and arena.player.camera.current)
	arena.queue_free()
	await process_frame
	# The last one standing earns the bonus, but the score decides the place.
	arena = open(3)
	await physics_frame
	arena.actors[1].life = 1
	arena.actors[2].life = 1
	arena.hit(arena.player, arena.actors[1])
	assert(arena.running)
	arena.hit(arena.player, arena.actors[2])
	assert(arena.finished and arena.scores[0] == 2 * 3 + arena.LAST_STANDING_POINTS)
	arena.show_menu()
	assert(arena.result.title == "VICTORY!" and arena.result.won and arena.result.note == "You finished 1st\nYour score: 9")
	arena.queue_free()
	await process_frame
	arena = open(3)
	await physics_frame
	arena.scores[1] = 12
	arena.actors[1].life = 1
	arena.actors[2].life = 1
	arena.hit(arena.actors[2], arena.actors[1])
	arena.hit(arena.player, arena.actors[2])
	assert(arena.finished and entry_of(arena, 1).place == 1 and entry_of(arena, 0).place == 2)
	arena.show_menu()
	assert(arena.result.title == "NICE TRY!" and not arena.result.won)
	arena.queue_free()
	await process_frame
	for count in [1, 2, 4, 5]:
		arena = open(count)
		await physics_frame
		assert(arena.actors.size() == count and arena.bots.size() == count - 1 and arena.match_report().size() == count)
		for actor in arena.actors:
			for other in actor.opponents:
				assert(actor.position.distance_to(other.position) >= 12.0)
		arena.queue_free()
		await process_frame
	print("TEST_RESULT: PASS")
	quit()
