extends SceneTree
## Room server with short matches, so the network test can play a whole championship.
## Start with -- --room-server --port=N, and --limit=N for longer matches.
## With --stall it also freezes, some time after a player is lost.
var limit := 6.0
var stall := false
var room: Node

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--limit="):
			limit = float(argument.trim_prefix("--limit="))
		elif argument == "--stall":
			stall = true
	room = load("res://scenes/multiplayer.tscn").instantiate()
	root.add_child(room)

func _physics_process(_delta: float) -> bool:
	if stall and room and room.playing and room.peers.size() == 2:
		stall = false
		create_timer(3.0).timeout.connect(OS.delay_msec.bind(16000))
	if room and room.playing and is_instance_valid(room.match_node):
		var arena: Node = room.match_node.arena
		if room.match_node.is_kangaroo():
			arena.race.elapsed = maxf(arena.race.elapsed, arena.race_duration - limit)
		elif arena.time_left > limit:
			arena.time_left = limit
		# Everyone scores, the last seat the most, so the ranking always has points.
		for slot in arena.actors.size():
			if room.match_node.game == 0:
				arena.actors[slot].photos = slot + 1
			elif room.match_node.game in [1, 5]:
				arena.scores[slot] = slot + 1
	return false