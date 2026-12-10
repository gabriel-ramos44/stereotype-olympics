extends SceneTree

# Run with a rendered Godot window and VSync disabled.
func _initialize() -> void:
	call_deferred("benchmark")

func benchmark() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var arena = load("res://scenes/courtyard_blockout.tscn").instantiate()
	root.add_child(arena)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(9, 4.5, 12)
	camera.look_at(Vector3(0, 4, -12))
	camera.current = true
	var marks = preload("res://scripts/scenery_splatters.gd").new()
	arena.add_child(marks)
	await physics_frame
	await physics_frame
	var random := RandomNumberGenerator.new()
	random.seed = 701
	marks.rng.seed = 702
	var placed := 0
	var start := Time.get_ticks_usec()
	while placed < 600:
		var p := Vector3(random.randf_range(-15, 14), 8, random.randf_range(-13, 10))
		var hit := camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 10, 1))
		if not hit.is_empty() and marks.place(hit.position, hit.normal, hit.collider):
			placed += 1
	print("BENCH adapter=", RenderingServer.get_video_adapter_name(), " resolution=", root.size, " placement_ms=", (Time.get_ticks_usec()-start)/1000.0)
	var dust = arena.find_children("*Dust", "CPUParticles3D", false, false)
	var results := {}
	for mode in ["base", "dust", "marks", "all", "all", "marks", "dust", "base"]:
		for emitter in dust:
			emitter.visible = mode in ["dust", "all"]
			emitter.emitting = emitter.visible
			if emitter.visible:
				emitter.restart()
		marks.visible = mode in ["marks", "all"]
		for frame in 40:
			await RenderingServer.frame_post_draw
		var timings: Array = results.get(mode, [])
		var previous := Time.get_ticks_usec()
		for frame in 120:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			timings.append((now - previous) / 1000.0)
			previous = now
		results[mode] = timings
		print("BENCH ", mode, " draws=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	for mode in results:
		var timings: Array = results[mode]
		timings.sort()
		print("RESULT ", mode, " median_ms=", timings[120], " p95_ms=", timings[228])
	quit()
