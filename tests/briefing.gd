extends SceneTree
## Instructions before each game: what the room shows, and the start of every practice match.
const Briefing = preload("res://scripts/ui/match_briefing.gd")
const SCENES = preload("res://scripts/multiplayer/network_match.gd").SCENES

func _initialize() -> void:
	call_deferred("run")

func screen_of(arena: Node) -> Array:
	return arena.find_children("*", "Control", true, false).filter(func(item): return item is Briefing)

func run() -> void:
	assert(Briefing.GAMES.size() == SCENES.size())
	var online := Briefing.new()
	online.online = true
	root.add_child(online)
	online.open(1)
	var asked := []
	online.ready_changed.connect(func(value: bool): asked.append(value))
	online.set_players({4: "Taylor", 0: "Gabriel"}, [4], 0)
	assert(online.players.map(func(player): return player.seat) == [0, 4] and online.button.text == "Ready")
	online.button.pressed.emit()
	assert(asked == [true] and online.is_open() and not online.is_ready(0), "Only the server marks a player")
	online.set_players({4: "Taylor", 0: "Gabriel"}, [0, 4], 0)
	assert(online.button.text == "Not Ready")
	online.button.pressed.emit()
	assert(asked == [true, false])
	# Ready waits for the map, and keeps the marks that arrive meanwhile.
	online.set_loading(true)
	online.button.pressed.emit()
	online.set_players({4: "Taylor", 0: "Gabriel"}, [4], 0)
	assert(asked.size() == 2 and online.button.text == "Loading..." and not online.button.has_focus())
	online.set_loading(false)
	assert(online.button.text == "Ready" and online.button.has_focus())
	online.close()
	assert(not online.is_open() and online.body.visible)
	await create_timer(0.7).timeout
	assert(not online.body.visible)
	online.queue_free()
	# The sweep hides the globe before the picture appears.
	var sweep := Briefing.new()
	sweep.online = true
	root.add_child(sweep)
	sweep.open(5, true)
	assert(not sweep.revealed)
	await sweep.covered
	assert(sweep.revealed and sweep.BOTTOM + sweep.reach >= sweep.size.x)
	await sweep.settled
	assert(is_zero_approx(sweep.reach) and sweep.words.modulate.a == 1.0)
	sweep.queue_free()
	for game in SCENES.size():
		Briefing.pending = true
		var arena: Node = load(SCENES[game]).instantiate()
		root.add_child(arena)
		await create_timer(0.5).timeout
		var found := screen_of(arena)
		assert(found.size() == 1 and found[0].is_open() and found[0].game == game and not Briefing.pending)
		var screen = found[0]
		# Nothing moves before Ready.
		if game in [1, 2, 3]:
			assert(not arena.can_process() and (arena.countdown_left if game == 1 else arena.race.countdown) == 3.0)
		elif game == 0:
			assert(not arena.started and arena.countdown_left == 0.0)
		else:
			assert(not arena.running)
		screen.button.pressed.emit()
		assert(not screen.is_open())
		await create_timer(0.5).timeout
		if game in Briefing.COUNTED:
			assert(not arena.running and screen.countdown.left > 0.0)
			await create_timer(3.4).timeout
			assert(arena.running and not screen.countdown.visible)
		elif game == 0:
			assert(arena.countdown_left > 0.0)
		else:
			assert(arena.can_process() and (arena.countdown_left if game == 1 else arena.race.countdown) < 3.0)
		root.remove_child(arena)
		arena.free()
		await process_frame
	# A replay of a game that begins by itself goes straight to the match.
	var again: Node = load(SCENES[1]).instantiate()
	root.add_child(again)
	assert(screen_of(again).is_empty() and again.can_process())
	again.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()