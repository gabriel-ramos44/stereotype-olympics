extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	arena.countdown_seconds = 0
	root.add_child(arena)
	await physics_frame
	await create_timer(0.5).timeout
	arena.opponent.ai_controller.attack_timer = 100
	arena.opponent.set_physics_process(false)
	arena.player.position = Vector3(-4, 0.01, -12)
	arena.opponent.position = Vector3(4, 0.01, -12)
	arena.charge = 0
	var weak: Vector3 = arena.throw_velocity()
	arena.charge = 1
	var strong: Vector3 = arena.throw_velocity()
	assert(strong.length() > weak.length())
	assert(weak.y > 0 and strong.y > 0)
	assert(strong.y - 18.0 * 2.0 < 0, "Gravity must turn ascent into descent")
	var start: Vector3 = arena.player.position + Vector3.UP * 1.2
	var end: Vector3 = arena.opponent.position + Vector3.UP
	var duration := 1.3
	arena.spawn_projectile(start, (end - start) / duration + Vector3.UP * 9 * duration, arena.player)
	await create_timer(2.2).timeout
	assert(arena.opponent.health == 2, "Ballistic hit should damage opponent")
	assert(arena.player.health == 3, "Owner should not be hit")
	print("PASS: ballistic hit, owner exclusion, charge strength")
	if not DisplayServer.get_name() == "headless":
		arena.charge = 0.7
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/preview.png")
	for i in range(2):
		arena.opponent.take_hit()
	assert(arena.finished)
	print("PASS: victory at three hits")
	await create_timer(0.3).timeout
	arena.queue_free()
	await create_timer(0.2).timeout
	print("TEST_RESULT: PASS")
	quit(0)
