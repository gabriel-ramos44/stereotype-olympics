extends SceneTree
## Room server with short matches, so the network test can play a whole championship.
## Start with -- --room-server --port=N.
const LIMIT := 6.0
var room: Node

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	room = load("res://scenes/multiplayer.tscn").instantiate()
	root.add_child(room)

func _physics_process(_delta: float) -> bool:
	if room and room.playing and is_instance_valid(room.match_node):
		var arena: Node = room.match_node.arena
		if room.match_node.is_kangaroo():
			arena.race.elapsed = maxf(arena.race.elapsed, arena.race_duration - LIMIT)
		elif arena.time_left > LIMIT:
			arena.time_left = LIMIT
	return false