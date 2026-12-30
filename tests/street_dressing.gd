extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280, 720)
	var arena = load("res://scenes/street_crossing.tscn").instantiate()
	root.add_child(arena)
	arena.start()
	arena.set_bots_enabled(false)
	arena.traffic.set_physics_process(false)
	arena.traffic.traffic_seed = 1701
	arena.traffic.reset()
	var dressing: Node3D = arena.find_child("StreetDressing", true, false)
	assert(dressing != null and dressing.has_node("MarketArrival") and dressing.has_node("StartingShops"))
	assert(dressing.find_children("*", "MultiMeshInstance3D", true, false).size() > 0, "Repeated architectural details must be batched")
	assert(dressing.physics.bodies.size() > 0, "Small props must have movable bodies")
	var loose: RigidBody3D = dressing.physics.bodies[0]
	var cups := loose.get_node("Details_tube") as MultiMeshInstance3D
	assert(cups.multimesh.instance_count == 8)
	var table_offset := loose.to_local(cups.global_position)
	var prop_home: Vector3 = loose.global_position
	loose.apply_central_impulse(Vector3(4, 2, 0) * loose.mass)
	for tick in 12:
		await physics_frame
	assert(loose.global_position.distance_to(prop_home) > 0.1, "Loose props must move under impulse")
	assert(loose.to_local(cups.global_position).is_equal_approx(table_offset), "Drinks follow the table")
	dressing.physics.reset()
	assert(loose.global_position.is_equal_approx(prop_home), "Round reset restores the prop")
	var textured_ground := 0
	var curbs := 0
	for mesh in arena.find_children("*", "MeshInstance3D", true, false):
		if mesh.material_override is ShaderMaterial and mesh.material_override.shader == preload("res://scripts/minigames/street/street_ground.gdshader"):
			if mesh.material_override.get_shader_parameter("curb"):
				curbs += 1
				assert(mesh.material_override == preload("res://scripts/minigames/street/street_ground.gd").material("curb"))
			else:
				textured_ground += 1
			var texture: Texture2D = mesh.material_override.get_shader_parameter("albedo_map")
			assert(texture != null and texture.get_width() == 1024 and texture.get_height() == 1024)
	assert(textured_ground == 6, "Road, both sidewalks, both medians and the connecting sidewalk must all be textured")
	assert(curbs == 2 * arena.section_count, "Both edges of each avenue use the shared curb material")
	for z in [10.0, -36.7]:
		for actor in arena.actors:
			actor.position.z = z
			actor.active = false
		arena.camera.initialized = false
		arena.camera._process(1.0)
		arena.traffic.update_interest()
		var original := 0
		for shown in [false, true]:
			dressing.visible = shown
			for frame in 5:
				await process_frame
			await RenderingServer.frame_post_draw
			var calls := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			if not shown:
				original = calls
			else:
				print("DRESSING_RENDER ", JSON.stringify({"z": z, "without_props": original, "with_props": calls, "extra_draw_calls": calls - original}))
				assert(calls - original < 100, "Small storefront clusters must retain a bounded draw-call cost")
				root.get_texture().get_image().save_png("res://tests/street-dressing-" + ("start" if z > 0 else "finish") + ".png")
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
