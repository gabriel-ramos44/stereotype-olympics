extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.countdown_seconds = 0
	arena.participant_count = 6
	root.add_child(arena)
	await create_timer(0.3).timeout
	arena.set_physics_process(false)
	arena.get_node("AmmoDirector").set_physics_process(false)
	for actor in arena.actors: actor.set_physics_process(false)
	for bot in arena.actors:
		if bot.is_player: continue
		bot.position = Vector3(0, 0.01, -12)
		Input.action_press("crouch")
		bot.start_mobility("Dodge Left", Vector3.LEFT, 0.38)
		bot.process_mobility(0.5)
		assert(not bot.crouching and bot.body_shape.shape.height > 1.7, "Local crouch must not change bot recovery posture")
		Input.action_release("crouch")
		bot.crouching = true
		bot.set_low_profile(true)
		bot._physics_process(0.016)
		assert(not bot.crouching and bot.body_shape.shape.height > 1.7, "Bot must recover a stale low capsule when clear")
		bot.position = arena.environment_builder.get_spawn(arena.actors.find(bot))
	var bot = arena.opponent
	bot.position = Vector3(0, 0.01, -12)
	arena.block(Vector3(0, 1.55, -12), Vector3(2, 0.3, 2), Color.WHITE)
	bot.set_low_profile(true)
	await physics_frame
	await physics_frame
	bot._physics_process(0.016)
	assert(bot.crouching and bot.body_shape.shape.height < 1, "AI must respect overhead clearance")
	bot.position.x = 3
	bot._physics_process(0.016)
	assert(not bot.crouching and bot.body_shape.shape.height > 1.7, "AI stands once clear without player input")
	Input.action_release("crouch")
	arena.queue_free()
	await create_timer(0.2).timeout
	print("PASS: five bots ignore local crouch, recover posture and respect ceilings")
	print("TEST_RESULT: PASS")
	quit(0)
