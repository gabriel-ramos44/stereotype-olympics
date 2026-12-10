extends SceneTree
## Rendered, fixed-pose comparison at 1280x720 with VSync disabled.

func _initialize() -> void:
	call_deferred("benchmark")

func benchmark() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.size = Vector2i(1280, 720)
	var arena = load("res://scenes/japan_subway.tscn").instantiate()
	arena.distraction_seed = 6351
	root.add_child(arena)
	arena.start_round()
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	print("BENCH adapter=", RenderingServer.get_video_adapter_name(), " resolution=", root.size)
	for slot in [0, 3]:
		arena.camera.frame_slot(slot)
		for frame in 60:
			await RenderingServer.frame_post_draw
		var timings: Array[float] = []
		var total := 0.0
		var previous := Time.get_ticks_usec()
		for frame in 360:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			var elapsed := (now - previous) / 1000.0
			timings.append(elapsed)
			total += elapsed
			previous = now
		timings.sort()
		print("RESULT slot=", slot, " mean_ms=", total / timings.size(), " median_ms=", timings[180], " p95_ms=", timings[342], " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	quit()
