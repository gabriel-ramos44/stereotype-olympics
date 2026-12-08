extends SceneTree
func _initialize():
	call_deferred("run")
func difference(a: Image, b: Image) -> int:
	var changed := 0
	for y in a.get_height():
		for x in a.get_width():
			var ca := a.get_pixel(x,y)
			var cb := b.get_pixel(x,y)
			if absf(ca.r-cb.r)+absf(ca.g-cb.g)+absf(ca.b-cb.b) > 0.012: changed += 1
	return changed
func run():
	root.size = Vector2i(640, 360)
	var dust = load("res://scenes/environment/india_air_dust.tscn").instantiate()
	root.add_child(dust)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0, 2.8, 8)
	camera.look_at(Vector3(0, 2.8, 0))
	camera.current = true
	dust.hide()
	await RenderingServer.frame_post_draw
	var background := root.get_texture().get_image()
	dust.show()
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	var first := root.get_texture().get_image()
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	var second := root.get_texture().get_image()
	var visible := difference(first, background)
	var moving := difference(first, second)
	assert(visible > 10, "Dust must actually render visible motes")
	assert(moving > 10, "Dust must visibly drift over time")
	first.save_png("res://tests/air-dust-preview.png")
	print("PASS: rendered air dust pixels=", visible, "; moving pixels=", moving)
	dust.queue_free()
	camera.queue_free()
	await create_timer(0.2).timeout
	quit()
