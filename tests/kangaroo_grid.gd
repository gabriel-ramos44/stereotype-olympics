extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var arena = load("res://scenes/kangaroo_course.tscn").instantiate()
	arena.team_size = 3
	arena.capture_mouse = false
	root.add_child(arena)
	for i in 6:
		await physics_frame
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	arena.player.visual.show()
	var center := Vector3.ZERO
	for actor in arena.actors:
		assert(actor.visual.rig.has_node("Shirt"))
		center += actor.global_position/6.0
	for layer in arena.find_children("*","CanvasLayer",true,false):
		layer.hide()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.fov = 36
	center.y += 1.0
	camera.position = center + Basis(Vector3.UP,arena.initial_yaw)*Vector3(4.9,2.5,-8.4)
	camera.look_at(center)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://tests/kangaroo-grid.png")==OK)
	print("TEST_RESULT: PASS")
	quit()

