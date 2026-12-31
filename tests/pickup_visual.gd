extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	arena.countdown_seconds = 0
	root.add_child(arena)
	await create_timer(0.3).timeout
	arena.set_physics_process(false)
	arena.player.set_physics_process(false)
	arena.opponent.set_physics_process(false)
	var pickup = arena.pickups[1]
	arena.camera.position = pickup.position + Vector3(1.8, 1.4, 2.4)
	arena.camera.look_at(pickup.position + Vector3.UP * 0.8)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/pickup-available.png")
	pickup.cooldown = 7
	await create_timer(0.1).timeout
	assert(pickup.display.visible and is_equal_approx(pickup.pickup_material.albedo_color.a, 0.22))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/pickup-ghost.png")
	pickup.cooldown = 0.01
	await create_timer(0.1).timeout
	assert(pickup.display.visible and pickup.pickup_material.albedo_color.a == 1)
	print("PASS: pickup stays visible during cooldown and returns opaque")
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit(0)
