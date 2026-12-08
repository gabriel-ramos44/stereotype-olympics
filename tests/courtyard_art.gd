extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var arena = load("res://scenes/india.tscn").instantiate()
	root.add_child(arena)
	await create_timer(0.4).timeout
	arena.set_physics_process(false)
	for actor in arena.actors:
		actor.set_physics_process(false)
	arena.get_node("AmmoDirector").set_physics_process(false)
	var art = arena.environment_builder.get_node("CourtyardArt")
	assert(not art.find_children("ArchitectureCollision", "StaticBody3D", true, false).is_empty(), "Architecture needs collision")
	var backdrop = art.get_node("CityBackdrop")
	assert(backdrop.find_children("*", "CollisionObject3D", true, false).is_empty(), "Remote city must not add gameplay blockers")
	for batch in backdrop.get_children():
		assert(batch.mesh.get_surface_count() > 0 and batch.mesh.get_aabb().size.length() > 50, "Backdrop geometry must survive scene serialization")
		assert(batch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	var caps: Array[Node] = art.find_children("WallCoping", "MeshInstance3D", true, false)
	for cap in caps:
		var bounds: AABB = cap.global_transform * cap.get_aabb()
		var wall = arena.environment_builder.get_node(str(cap.get_parent().name).trim_suffix("Dressing"))
		var wall_top: float = wall.position.y + wall.get_node("Mesh").mesh.size.y / 2
		assert(bounds.end.y > wall_top + 0.015, "Coping top must not coincide with wall top")
		for other in caps:
			if other == cap:
				continue
			var other_bounds: AABB = other.global_transform * other.get_aabb()
			assert(not bounds.grow(-0.001).intersects(other_bounds.grow(-0.001)), "Coping corners must meet without overlapping")
	arena.hud.hide()
	arena.camera.position = Vector3(-14, 3.3, -11)
	arena.camera.look_at(Vector3(6, 2.8, 9))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/courtyard-art.png")
	print("PASS: scenery has architecture collision; visible objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), "; draw calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	for index in range(3):
		arena.camera.position = [Vector3(-9, 8, -8), Vector3(-3, 7, -8), Vector3(-9, 6, -1)][index]
		arena.camera.look_at(Vector3(-5.8, 2.2, -4.7))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/wall-coping-%d.png" % index)
	print("PASS: coping clears wall tops and has no overlapping corner faces")
	var corner_index := 0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			arena.camera.position = Vector3(sx * 14.5, 3.2, sz * 10.5)
			arena.camera.look_at(Vector3(sx * 18.5, 2.8, sz * 15.5))
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://tests/map-corner-%d.png" % corner_index)
			corner_index += 1
	for direction in range(4):
		arena.camera.position = Vector3(0, 5, 0)
		var angle := direction * PI / 2
		arena.camera.look_at(Vector3(cos(angle) * 35, 8, sin(angle) * 35))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/city-view-%d.png" % direction)
	print("PASS: saved background geometry, no background collision or shadow casting, four skyline views")
	arena.camera.position = Vector3(-2.5, 2.3, -12)
	arena.camera.look_at(Vector3(-2.5, 2, -17))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/seam-filled.png")
	arena.camera.position = Vector3(11, 7, 8)
	arena.camera.look_at(Vector3(20, 1, 17))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/roof-backing.png")
	arena.queue_free()
	await create_timer(0.2).timeout
	print("TEST_RESULT: PASS")
	quit(0)
