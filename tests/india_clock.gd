extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	root.add_child(arena)
	var start: Vector3 = arena.opponent.position
	await create_timer(.35).timeout
	assert(arena.hud.clock.beat == 3)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	arena._unhandled_input(click)
	assert(not arena.charging and arena.time_left == arena.round_duration)
	arena.set_match_paused(true)
	var left: float = arena.countdown_left
	await create_timer(.2).timeout
	assert(arena.countdown_left == left)
	arena.set_match_paused(false)
	await create_timer(.1).timeout
	assert(arena.opponent.position == start)
	while arena.countdown_left > 0:
		await physics_frame
	await create_timer(.15).timeout
	assert(arena.hud.clock.beat == 0 and arena.time_left < arena.round_duration)
	arena.player.take_hit(false, arena.opponent)
	await create_timer(.06).timeout
	assert(arena.hud.hearts.scale.x > 1 and arena.hud.hearts.health == 2)
	arena.time_left = .05
	await create_timer(.25).timeout
	assert(arena.time_left == 0 and arena.finished, "Time ends the round with both alive")
	assert(arena.scores == [0, 1], "Nobody is the last one standing")
	assert(arena.hud.result.visible and not arena.hud.clock.visible)
	assert(arena.hud.result.title == "NICE TRY!" and arena.hud.result.note == "You finished 2nd\n0 points")
	await create_timer(.8).timeout
	print("TEST_RESULT: PASS")
	quit()
