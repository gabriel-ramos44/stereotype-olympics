extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var arena = load("res://scenes/kangaroo_arcade.tscn").instantiate()
	arena.capture_mouse = false
	arena.show_riders = false
	arena.team_size = 3
	root.add_child(arena)
	var actor = arena.player
	await frames(5)
	actor.move_input = Vector2(0, 1)
	await frames(60)
	var run_speed := Vector2(actor.velocity.x, actor.velocity.z).length()
	assert(run_speed > 6 and run_speed < 6.36, "Ordinary forward movement reaches running speed")
	actor.jump_held = true
	var start: Vector3 = actor.position
	for i in 550:
		await frames(1)
		assert(Vector2(actor.velocity.x, actor.velocity.z).length() <= 10.501, "Hop speed is capped")
	assert(-actor.velocity.z > 10 and actor.position.z < start.z - 40, "Holding forward and jump gains speed with actual displacement, no strafe needed")
	for i in 60:
		actor.view_yaw += 0.004
		await frames(1)
	assert(Vector2(actor.velocity.x, actor.velocity.z).length() > 10, "Gentle steering keeps momentum")
	actor.move_input = Vector2(0, -1)
	var minimum := 100.0
	for i in 80:
		await frames(1)
		minimum = minf(minimum, Vector2(actor.velocity.x, actor.velocity.z).length())
	assert(minimum < 8 and actor.velocity.z > 0, "Sharp turn loses speed and redirects without mouse strafing")
	actor.jump_held = false
	actor.move_input = Vector2.ZERO
	await frames(160)
	assert(actor.is_on_floor() and actor.velocity.length() < 0.01, "Release lands and brakes")
	actor.reset_at(Vector3(0, 0.02, 0))
	await frames(5)
	actor.jump_held = true
	await frames(160)
	assert(Vector2(actor.position.x, actor.position.z).length() < 0.01, "Stationary hopping cannot manufacture horizontal momentum")
	assert(arena.actors.size() == 6, "Arcade profile supports the full actor roster")
	arena.queue_free()
	await frames(2)
	print("TEST_RESULT: PASS")
	quit()
