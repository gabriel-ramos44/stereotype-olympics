extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var scene = load("res://scenes/kangaroo_ocean.tscn").instantiate()
	scene.capture_mouse = false
	root.add_child(scene)
	for i in 100:
		await physics_frame
	assert(scene.player.is_on_floor(), "Source spawn settles on imported collision")
	assert(scene.get_node("Ocean/SolidBrushes").get_child_count() > 300, "Solid BSP brushes imported")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/ocean-spawn.png")
	var toggle := InputEventKey.new()
	toggle.physical_keycode = KEY_V
	toggle.pressed = true
	var velocity: Vector3 = scene.player.velocity
	Input.parse_input_event(toggle)
	for i in 3:
		await process_frame
	assert(scene.first_person and not scene.player.visual.visible, "V enables clear first-person view")
	assert(scene.actors[1].visual.visible, "Only the local mount is hidden")
	assert(scene.camera.position.distance_to(scene.player.position + Vector3.UP * 1.65) < 0.001, "First-person eye follows the physical rider")
	assert(scene.player.velocity.is_equal_approx(velocity), "Toggle does not change velocity")
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/ocean-first-person.png")
	toggle.echo = true
	Input.parse_input_event(toggle)
	await process_frame
	assert(scene.first_person, "Key repeat cannot flicker between views")
	toggle.echo = false
	Input.parse_input_event(toggle)
	for i in 3:
		await process_frame
	assert(not scene.first_person and scene.player.visual.visible, "V restores mount and third-person camera")
	var start: Vector3 = scene.player.position
	scene.player.jump_held = true
	var highest := start.y
	for i in 30:
		await physics_frame
		highest = maxf(highest, scene.player.position.y)
	assert(highest > start.y + 1, "Jump leaves imported floor")
	scene.player.jump_held = false
	for i in 90:
		await physics_frame
	assert(scene.player.is_on_floor(), "Rider lands on imported geometry")
	scene.player.reset_at(Vector3(0, -501, 0))
	for i in 100:
		await physics_frame
	assert(scene.player.position.distance_to(start) < 1, "Fall recovery returns to Source spawn")
	scene.set_process(false)
	scene.camera.position = scene.spawn_origin + Vector3(30, 55, 40)
	scene.camera.look_at(scene.spawn_origin + Vector3(0, 0, -25))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/ocean-overview.png")
	scene.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
