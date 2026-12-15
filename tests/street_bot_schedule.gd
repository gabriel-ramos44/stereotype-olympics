extends SceneTree

class ProbeBot extends "res://scripts/minigames/street/street_bot.gd":
	var checks: Array[int] = []
	var tick := 0
	var clear := false
	func route_is_clear(_exit: float) -> bool:
		checks.append(tick)
		return clear

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.team_size = 3
	arena.section_count = 1
	root.add_child(arena)
	arena.set_bots_enabled(false)
	arena.start()
	var probes := []
	for old in arena.bots:
		old.set_physics_process(false)
		var bot := ProbeBot.new()
		bot.actor = old.actor
		bot.arena = arena
		arena.add_child(bot)
		bot.set_physics_process(false)
		bot.actor.position.z = 8.0
		probes.append(bot)
	for tick in 60:
		for bot in probes:
			bot.tick = tick
			bot._physics_process(1.0 / 60.0)
			assert(bot.actor.move_input == Vector2.ZERO, "Waiting bots remain safely stopped between route queries")
	for bot in probes:
		assert(bot.checks.size() >= 6 and bot.checks.size() <= 7, "Route scans run at 150ms intervals, not every physics frame")
	assert(probes[0].checks[0] != probes[1].checks[0], "Bots stagger their route scans")
	var bot = probes[0]
	var count: int = bot.checks.size()
	bot.actor.active = false
	bot._physics_process(1.0)
	assert(bot.checks.size() == count, "Inactive/crashed actors do not scan routes")
	bot.actor.active = true
	bot.clear = true
	bot.reset_decisions()
	for tick in 10:
		bot._physics_process(1.0 / 60.0)
	assert(bot.committed_exit == -2.0 and bot.actor.move_input.y < 0, "A fresh safe query immediately starts real movement")
	bot.reset_decisions()
	assert(bot.committed_exit == INF, "Respawn/reset discard the committed crossing")
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
