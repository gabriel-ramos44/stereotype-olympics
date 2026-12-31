extends SceneTree
## Esc pause in the subway and in both kangaroo races.
const Pause = preload("res://scripts/ui/practice_pause.gd")
const Briefing = preload("res://scripts/ui/match_briefing.gd")

func _initialize() -> void:
	call_deferred("run")

func escape() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event)
	await process_frame

func pause_of(arena: Node) -> Array:
	return arena.get_children().filter(func(child): return child is Pause)

func clock(arena: Node) -> Array:
	return [arena.countdown_left, arena.time_left] if "passenger" in arena else [arena.race.countdown, arena.race.elapsed]

func check(arena: Node, id: String) -> void:
	var pause = pause_of(arena)[0]
	# During the countdown and during the match.
	for wait in [0.4, 3.4]:
		await create_timer(wait).timeout
		await escape()
		assert(paused and pause.sidebar.visible and not arena.hud.visible)
		var before := clock(arena)
		await create_timer(0.4).timeout
		assert(clock(arena) == before, "Nothing moves while paused")
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://tests/pausa-%s.png" % id)
		assert(root.get_visible_rect().encloses(pause.sidebar.list.bounds()))
		await escape()
		assert(not paused and not pause.sidebar.visible and arena.hud.visible)
		await create_timer(0.2).timeout
		assert(clock(arena) != before)
	await escape()
	pause.sidebar.list.buttons[1].pressed.emit()
	assert(not paused and not pause.sidebar.visible and clock(arena)[0] > 2.5, "Restart begins again from the countdown")

func run() -> void:
	var arena: Node = load("res://scenes/japan_subway.tscn").instantiate()
	arena.participant_count = 2
	root.add_child(arena)
	await process_frame
	assert(arena.briefing.is_open() and not pause_of(arena)[0].available.call(), "The instructions keep Esc")
	arena.start_round()
	await check(arena, "metro")
	# A held photo does not survive the pause.
	arena.countdown_left = 0.0
	arena.started = true
	arena.passenger.phase = arena.Passenger.Phase.PHONE
	arena.passenger.remaining = 5.0
	arena.left_pressed = true
	arena.update_local_capture()
	assert(arena.player.raised)
	await escape()
	assert(not arena.left_pressed and not arena.player.raised and arena.player.photos == 0)
	await escape()
	arena.finish_round()
	await escape()
	assert(not paused, "The result has its own choices")
	arena.queue_free()
	await process_frame
	for map in ["course", "circuit"]:
		Briefing.pending = true
		arena = load("res://scenes/kangaroo_%s.tscn" % map).instantiate()
		root.add_child(arena)
		await process_frame
		assert(not arena.can_process())
		var screen = arena.find_children("*", "Control", true, false).filter(func(item): return item is Briefing)[0]
		screen.button.pressed.emit()
		await check(arena, "canguru-" + map)
		await escape()
		arena.free()
		assert(not paused, "Leaving never keeps the game paused")
		await process_frame
	arena = load("res://scenes/kangaroo_course.tscn").instantiate()
	arena.set_meta("online", true)
	root.add_child(arena)
	assert(pause_of(arena).is_empty())
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
