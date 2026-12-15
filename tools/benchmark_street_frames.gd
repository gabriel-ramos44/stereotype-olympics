extends SceneTree
## Run with --fixed-fps 60 --disable-vsync --resolution 1280x720 --script res://tools/benchmark_street_frames.gd
func _initialize() -> void:
	call_deferred("benchmark")

func benchmark() -> void:
	root.size = Vector2i(1280, 720)
	for trial in 3:
		seed(1701)
		var arena = load("res://scenes/street_crossing.tscn").instantiate()
		arena.team_size = 3
		root.add_child(arena)
		arena.traffic.traffic_seed = 1701
		arena.traffic.reset()
		arena.start()
		for actor in arena.actors:
			actor.position.z = -13.75
			arena.traffic.sync_actor(actor)
		for warmup in 60:
			await RenderingServer.frame_post_draw
		var start := Time.get_ticks_usec()
		for frame in 180:
			await RenderingServer.frame_post_draw
		print("STREET_FRAME trial=", trial, " mean_ms=", (Time.get_ticks_usec() - start) / 180000.0)
		arena.queue_free()
		await process_frame
	quit()
