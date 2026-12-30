extends SceneTree
## Reproducible snapshots and timings for render-only map optimizations.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.size = Vector2i(1280,720)
	var label := OS.get_environment("KANGAROO_PROFILE_LABEL")
	if label.is_empty():
		label = "current"
	var start := Time.get_ticks_msec()
	var packed: PackedScene = load("res://scenes/kangaroo_circuit.tscn")
	var load_ms := Time.get_ticks_msec()-start
	var arena = packed.instantiate()
	arena.capture_mouse = false
	root.add_child(arena)
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	arena.player.visual.visible = false
	var ocean: MeshInstance3D = arena.get_node("Course/AustralianCoast/Ocean")
	var still_water := ocean.material_override.duplicate() as ShaderMaterial
	var still_shader := Shader.new()
	still_shader.code = still_water.shader.code.replace("TIME","0.0")
	still_water.shader = still_shader
	ocean.material_override = still_water
	var physics: Array[String] = []
	for node in arena.get_node("Course").find_children("*","CollisionShape3D",true,false):
		var data: Variant
		if node.shape is BoxShape3D:
			data = node.shape.size
		elif node.shape is ConvexPolygonShape3D:
			data = node.shape.points
		else:
			assert(false,"Add the map's collision shape to the snapshot")
		physics.append(str(node.get_path())+var_to_str(node.global_transform)+var_to_str(data))
	var views := [
		["start",Vector3(0,2,2),Vector3(0,1,-30)],
		["course",Vector3(44,22,-37),Vector3(24,-9,-55)],
		["coast",Vector3(114,55,40),Vector3(27,0,-40)],
		["cliff",Vector3(-8,8,-25),Vector3(-58,7,-61)]
	]
	for section in [1,3,5]:
		var target: Vector3 = arena.get_node("Course/Route").get_child(section*8+4).global_position
		views.append(["section%d" % section,target+Vector3(12,14,16),target])
	var results: Dictionary = {"load_ms":load_ms,"physics":physics,"views":[]}
	for view in views:
		arena.camera.global_position = view[1]
		arena.camera.look_at(view[2])
		for frame in 45:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/kangaroo-profile-%s-%s.png" % [label,view[0]])
		if results.views.size() >= 3:
			continue
		var samples: Array[float] = []
		for frame in 360:
			var tick := Time.get_ticks_usec()
			await process_frame
			samples.append((Time.get_ticks_usec()-tick)/1000.0)
		samples.sort()
		var measurement := {"view":view[0],"median_ms":samples[180],"p95_ms":samples[342],
			"draws":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)}
		results.views.append(measurement)
		print("PROFILE ",JSON.stringify(measurement))
	var output := FileAccess.open("res://tests/kangaroo-profile-%s.log" % label,FileAccess.WRITE)
	output.store_string(JSON.stringify(results))
	output.close()
	print("PROFILE load_ms=",load_ms)
	arena.queue_free()
	await process_frame
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
