extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var match_node = load("res://scenes/kangaroo_course.tscn").instantiate()
	match_node.capture_mouse = false
	root.add_child(match_node)
	for i in 10:
		await physics_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-course-start.png")
	var toggle := InputEventKey.new()
	toggle.physical_keycode = KEY_V
	toggle.pressed = true
	Input.parse_input_event(toggle)
	for i in 3:
		await process_frame
	assert(match_node.first_person and not match_node.player.visual.visible)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-course-first-person.png")
	toggle.echo = true
	Input.parse_input_event(toggle)
	await process_frame
	assert(match_node.first_person)
	toggle.echo = false
	Input.parse_input_event(toggle)
	await process_frame
	assert(match_node.first_person and not match_node.player.visual.visible)
	assert(match_node.first_person_view.arms.size() == 2)
	assert(match_node.actors[1].visual.visible)
	match_node.first_person_view.present(0, false, Vector3.ZERO)
	match_node.set_process(false)
	var route: Node3D = match_node.get_node("Course/Route")
	var bounds := AABB(route.get_child(0).global_position, Vector3.ZERO)
	for marker: Node3D in route.get_children():
		bounds = bounds.expand(marker.global_position)
	var center := bounds.get_center()
	match_node.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	match_node.camera.size = maxf(bounds.size.x + 20, bounds.size.z / (1280.0 / 720.0) + 20)
	match_node.camera.position = center + Vector3.UP * 180
	match_node.camera.look_at(center, Vector3.RIGHT)
	match_node.camera.far = 600
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-course-overview.png")
	match_node.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	for section in 5:
		var target: Vector3 = route.get_child(section * 8 + 4).global_position
		match_node.camera.position = target + Vector3(11, 12, 14)
		match_node.camera.look_at(target, Vector3.UP)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/kangaroo-course-section%d.png" % (section + 1))
	var spider = match_node.get_node("Course/RockSpider")
	match_node.first_person_view.present(0, false, Vector3.ZERO)
	var start: Vector3 = spider.animal.global_position
	var first_leg: Transform3D = spider.legs[1].transform
	for frame in 60:
		await physics_frame
	assert(spider.animal.global_position.distance_to(start) > .1, "The spider patrols the rocks")
	assert(spider.legs[1].transform != first_leg, "Spider legs articulate while walking")
	assert(spider.legs.size() == 16)
	match_node.camera.position = spider.animal.global_position + Vector3(3,2.4,3)
	match_node.camera.look_at(spider.animal.global_position+Vector3.UP*.35)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-outback-spider.png")
	root.size = Vector2i(960, 540)
	await process_frame
	match_node.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
