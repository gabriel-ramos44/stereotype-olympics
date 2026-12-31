extends SceneTree
## Frame times of the six games with six characters. Needs a window. Optional: -- <game indexes>.
const SCENES = preload("res://scripts/multiplayer/network_match.gd").SCENES
const SAMPLES := 480

func _initialize() -> void:
	call_deferred("run")

func milliseconds(since: int) -> float:
	return (Time.get_ticks_usec() - since) / 1000.0

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var games: Array = Array(OS.get_cmdline_user_args()).map(func(text): return int(text))
	if games.is_empty():
		games = range(SCENES.size())
	for game: int in games:
		seed(1701)
		var began := Time.get_ticks_usec()
		var scene: PackedScene = load(SCENES[game])
		var loading := milliseconds(began)
		began = Time.get_ticks_usec()
		var arena: Node = scene.instantiate()
		if "participant_count" in arena:
			arena.participant_count = 6
		elif "team_size" in arena:
			arena.team_size = 3
		root.add_child(arena)
		var setup := milliseconds(began)
		if arena.has_method("start"):
			arena.start()
		elif arena.has_method("start_round"):
			arena.start_round()
		var previous := Time.get_ticks_usec()
		var opening := []
		while milliseconds(began) < 5000.0:
			await RenderingServer.frame_post_draw
			opening.append(milliseconds(previous))
			previous = Time.get_ticks_usec()
		var frames := []
		var process := 0.0
		var physics := 0.0
		var render_cpu := 0.0
		var render_gpu := 0.0
		for sample in SAMPLES:
			await RenderingServer.frame_post_draw
			frames.append(milliseconds(previous))
			previous = Time.get_ticks_usec()
			process += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			physics += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			render_cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
			render_gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		var worst := frames.max() as float
		frames.sort()
		opening.sort()
		opening.reverse()
		print("GAME %d actors=%s load=%.0f setup=%.0f opening_worst=%s | median=%.1f p95=%.1f p99=%.1f max=%.1f | process=%.1f physics=%.1f render_cpu=%.1f gpu=%.1f | draws=%d objects=%d primitives=%d" % [game, arena.actors.size() if "actors" in arena else "?", loading, setup, opening.slice(0, 4).map(func(value): return roundi(value)), frames[SAMPLES / 2], frames[int(SAMPLES * 0.95)], frames[int(SAMPLES * 0.99)], worst, process / SAMPLES, physics / SAMPLES, render_cpu / SAMPLES, render_gpu / SAMPLES, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
		began = Time.get_ticks_usec()
		root.remove_child(arena)
		arena.free()
		scene = null
		print("  freed in %.0f" % milliseconds(began))
		await process_frame
	print("TEST_RESULT: PASS")
	quit()
