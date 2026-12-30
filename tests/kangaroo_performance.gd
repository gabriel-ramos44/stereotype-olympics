extends SceneTree
## Repeatable CPU benchmark. Run with rendering for frame timing as well.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var scene := load("res://scenes/kangaroo_course.tscn") as PackedScene
	var started := Time.get_ticks_usec()
	var arena = scene.instantiate()
	arena.capture_mouse = false
	arena.team_size = 3
	root.add_child(arena)
	var startup := Time.get_ticks_usec() - started
	for tick in 120:
		await physics_frame
	arena.set_physics_process(false)
	for actor in arena.actors:
		actor.set_physics_process(false)
		actor.visual.motion.set_physics_process(false)
	var visual = arena.player.visual
	# Compare cached results against forced recalculation, including parent motion.
	for lean in [0.0, .25, -.1, 0.0]:
		visual.motion.rotation.x = lean * .3
		visual.animate_rider(lean)
		var expected: Array[Quaternion] = []
		for bone in visual.rig.get_bone_count():
			expected.append(visual.rig.get_bone_pose_rotation(bone))
		visual.animate_rider(lean)
		for bone in expected.size():
			assert(expected[bone].is_equal_approx(visual.rig.get_bone_pose_rotation(bone)))
		visual.last_lean = INF
		visual.animate_rider(lean)
		for bone in expected.size():
			assert(expected[bone].is_equal_approx(visual.rig.get_bone_pose_rotation(bone)), "Cached IK matches recomputation")
	visual.motion.rotation.x = 0
	visual.animate_rider(0.0)
	var results := {"startup_six_actors_ms": startup / 1000.0}
	for moving in [false, true]:
		var samples: Array[float] = []
		for repeat in 5:
			started = Time.get_ticks_usec()
			for tick in 1000:
				for actor in arena.actors:
					actor.visual.animate_rider(sin(tick * .1) * .2 if moving else 0.0)
			samples.append((Time.get_ticks_usec()-started)/1000.0)
		samples.sort()
		results["rider_moving_6000_calls_ms" if moving else "rider_idle_6000_calls_ms"] = samples[2]
	# All six motion controllers, including their animal rigs, on a resting floor.
	for tick in 1000:
		for actor in arena.actors:
			actor.visual.motion._physics_process(.01)
	started = Time.get_ticks_usec()
	for tick in 1000:
		for actor in arena.actors:
			actor.visual.motion._physics_process(.01)
	results["idle_motion_6000_ticks_ms"] = (Time.get_ticks_usec()-started)/1000.0
	var frames: Array[float] = []
	for frame in 120:
		started = Time.get_ticks_usec()
		await process_frame
		frames.append((Time.get_ticks_usec()-started)/1000.0)
	frames.sort()
	results["frame_median_ms"] = frames[60]
	results["render_objects"] = Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	results["render_draw_calls"] = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	print("KANGAROO_BENCHMARK ", JSON.stringify(results))
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
