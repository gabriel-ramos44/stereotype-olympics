extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var arena = load("res://scenes/india.tscn").instantiate()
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
	arena.player.take_hit()
	await create_timer(.06).timeout
	assert(arena.hud.hearts.scale.x > 1 and arena.hud.hearts.health == 2)
	arena.time_left = .05
	await create_timer(.25).timeout
	assert(arena.time_left < 0 and not arena.finished)
	for i in 3:
		arena.opponent.take_hit()
	assert(arena.finished and arena.hud.result.visible and not arena.hud.clock.visible)
	await create_timer(.8).timeout
	print("TEST_RESULT: PASS")
	quit()
