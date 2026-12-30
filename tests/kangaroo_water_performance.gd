extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var arena = load("res://scenes/kangaroo_circuit.tscn").instantiate()
	arena.capture_mouse = false
	root.add_child(arena)
	for frame in 30:
		await process_frame
	arena.set_process(false)
	arena.set_physics_process(false)
	for actor in arena.actors:
		actor.set_physics_process(false)
	arena.camera.position = Vector3(44,22,-37)
	arena.camera.look_at(Vector3(24,-9,-55))
	var water: MeshInstance3D = arena.get_node("Course/AustralianCoast/Ocean")
	for visible_water in [false,true]:
		water.visible = visible_water
		for warmup in 30:
			await process_frame
		var samples: Array[float] = []
		for frame in 120:
			var start := Time.get_ticks_usec()
			await process_frame
			samples.append((Time.get_ticks_usec()-start)/1000.0)
		samples.sort()
		print("WATER_BENCHMARK visible=",visible_water," median_ms=",samples[60]," p95_ms=",samples[114])
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
