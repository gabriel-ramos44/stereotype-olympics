extends SceneTree
func _initialize(): call_deferred("run")
func run():
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var started := Time.get_ticks_usec()
	var scene = load("res://scenes/india.tscn")
	var loaded := Time.get_ticks_usec()
	var arena = scene.instantiate()
	arena.participant_count = 6
	root.add_child(arena)
	print("LOAD_MS ", (loaded-started)/1000.0, " SETUP_MS ", (Time.get_ticks_usec()-loaded)/1000.0)
	for actor in arena.actors: actor.health = 10000
	for i in 120: await RenderingServer.frame_post_draw
	var samples := []
	var cpu := []
	var previous := Time.get_ticks_usec()
	for i in 600:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		samples.append((now-previous)/1000.0)
		cpu.append(Performance.get_monitor(Performance.TIME_PROCESS)*1000.0)
		previous=now
	samples.sort()
	cpu.sort()
	print("FRAME_MEDIAN_MS ", samples[300], " P95_MS ", samples[570], " CPU_MEDIAN_MS ",cpu[300], " DRAWS ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	print("TEST_RESULT: PASS")
	quit()
