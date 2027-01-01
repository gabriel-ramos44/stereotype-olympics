extends SceneTree
## Someone leaves in the middle of each match, on the server and on the other copies.
const Match = preload("res://scripts/multiplayer/network_match.gd")
const SEATS := [0, 1, 3, 4]

func _initialize() -> void:
	call_deferred("run")

func open(game: int, slot: int, server: bool) -> Node:
	var node := Match.new()
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	root.add_child(viewport)
	viewport.add_child(node)
	node.setup(game, 6, SEATS, slot, server, 9571)
	return node

func slots(node: Node) -> Array:
	var found: Array = node.arena.match_report().map(func(entry: Dictionary): return entry.slot)
	found.sort()
	return found

func sync(server: Node, client: Node) -> void:
	client.apply_snapshot(bytes_to_var(var_to_bytes(server.snapshot())))

func leave(server: Node, client: Node, slot: int) -> void:
	server.vacate(slot)
	client.vacate(slot)
	sync(server, client)
	for node in [server, client]:
		assert(not node.arena.actors[slot].visible and slot not in slots(node))

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	for game in 6:
		var server := open(game, 0, true)
		var client := open(game, 0, false)
		var arena: Node3D = server.arena
		var copy: Node3D = client.arena
		if game == 0:
			copy.hud.route.set_names({0: "Ana", 1: "Bea", 3: "Cid", 4: "Duda"})
			arena.advance(arena.countdown_left)
		elif game == 1:
			arena.countdown_left = 0.0
		elif server.is_kangaroo():
			arena.race.countdown = 0.0
		await frames(3)
		sync(server, client)
		leave(server, client, 1)
		assert(slots(server) == [0, 3, 4] and slots(client) == [0, 3, 4])
		await frames(3)
		sync(server, client)
		assert(not arena.finished and not copy.finished, "The others keep playing")
		server.receive_input(1, Vector2(0, -1), 0, 0, 65)
		await frames(3)
		match game:
			0:
				assert(copy.hud.route.visible_slots == [0, 3, 4] and not copy.hud.route.name_labels[1].visible)
				for slot in [0, 3]:
					arena.actors[slot].catch_attempt()
				assert(not arena.finished)
				leave(server, client, 4)
				await frames(2)
			1:
				assert(arena.scores == [0, 0, 0, 0, 0, 0] and arena.living_actors().size() == 3)
				# The watched rival leaves and the camera finds someone else.
				while arena.actors[0].health > 0:
					arena.actors[0].take_hit(false, arena.actors[3])
				sync(server, client)
				copy.update_watched(5.0)
				copy.update_watched(5.0)
				assert(copy.watched == copy.actors[3])
				client.vacate(3)
				copy.update_watched(5.0)
				assert(copy.watched == copy.actors[4])
				leave(server, client, 3)
				assert(arena.finished and arena.scores[4] == arena.LAST_STANDING_POINTS)
				assert(slots(server) == [0, 4])
			2, 3:
				arena.race.arrive(0, 20.0)
				sync(server, client)
				copy.update_watched(5.0)
				copy.watch(copy.actors[3])
				copy.chosen = true
				leave(server, client, 3)
				copy.update_watched(5.0)
				assert(copy.watched == copy.actors[4] and not arena.finished)
				leave(server, client, 4)
				await frames(2)
			4:
				# One crosses and leaves, another leaves while knocked down.
				arena.actors[3].position.z = arena.FINISH_Z - 0.2
				arena.check_finish()
				assert(arena.arrivals == [3])
				leave(server, client, 3)
				arena.crashes[arena.actors[4]].begin(Vector3.RIGHT, 8.0)
				arena.arrive(0)
				sync(server, client)
				copy._process(5.0)
				assert(copy.camera.actor == copy.actors[4])
				leave(server, client, 4)
				await frames(3)
				assert(arena.standings == [0])
			5:
				assert(copy.match_hud.count == "3/3" and arena.scores.max() == 0)
				arena.actors[0].life = 1
				arena.hit(arena.actors[3], arena.actors[0])
				sync(server, client)
				assert(not arena.finished)
				# The watched rival leaves and the camera finds someone else.
				copy.watch(copy.actors[3])
				client.vacate(3)
				copy._process(5.0)
				assert(copy.overview.subject == copy.actors[4])
				leave(server, client, 3)
				assert(arena.scores[4] == arena.LAST_STANDING_POINTS and slots(server) == [0, 4])
		assert(arena.finished, "Nobody waits for whoever left")
		sync(server, client)
		assert(copy.finished and slots(client) == slots(server))
		print("PASS: game ", game)
		for node in [server, client]:
			node.get_parent().queue_free()
		await process_frame
	print("TEST_RESULT: PASS")
	quit()
