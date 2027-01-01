extends SceneTree
## Run in separate processes with --role=host or --role=guest against a room server.
var room: Node
var guest := false
var code_path := ""
var endpoint := "127.0.0.1:27821"
var deadline := 0
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument == "--role=guest":
			guest = true
		elif argument.begins_with("--code-file="):
			code_path = argument.trim_prefix("--code-file=")
	deadline = Time.get_ticks_msec() + 280000
	room = load("res://scenes/multiplayer.tscn").instantiate()
	root.add_child(room)
	room.auto_host_local = false
	room.menu.choices[1 if guest else 0].pressed.emit()
	room.nickname.text = "Guest" if guest else "Host"
	room.address.text = endpoint
	if guest:
		while (not FileAccess.file_exists(code_path) or FileAccess.get_file_as_string(code_path).strip_edges().length() != 6) and check_time():
			await process_frame
		room.code.text = FileAccess.get_file_as_string(code_path).strip_edges()
	print("Connecting as ", room.nickname.text, " code=", room.code.text)
	room.menu.confirm.pressed.emit()
	while room.room_code.is_empty() and check_time():
		await process_frame
	print("Joined ", room.room_code)
	if not guest:
		var file := FileAccess.open(code_path, FileAccess.WRITE)
		file.store_string(room.room_code)
		file.close()
	while room.local_room.size() < 2 and check_time():
		await process_frame
	print("Both members ready")
	var drawn := []
	var total := 0
	for turn in range(5):
		var id: int = room.multiplayer.get_unique_id()
		assert(not room.local_room[id].ready, "Everyone marks Ready again for each match")
		if not guest:
			# An early Start is ignored until both players are ready.
			room.request_start.rpc_id(1)
		room.mark_ready.rpc_id(1, true)
		while not room.can_start(room.local_room) and check_time():
			await process_frame
		assert(not room.loading and not room.playing)
		if not guest:
			room.request_start.rpc_id(1)
		while (not room.is_briefing() or room.briefing.loading) and check_time():
			await process_frame
		# The match waits for both, and a mark can be taken back.
		if guest:
			await create_timer(1.0).timeout
			assert(room.is_briefing() and not room.playing)
		else:
			for value in [true, false]:
				room.briefing.button.pressed.emit()
				while room.is_briefing() and room.briefing.is_ready(0) != value and check_time():
					await process_frame
				assert(room.is_briefing() and not room.playing)
		room.briefing.button.pressed.emit()
		while not room.playing and check_time():
			await process_frame
		assert(not room.is_briefing())
		var game: int = room.current_game
		drawn.append(game)
		while not room.match_node.snapshot_received and check_time():
			await process_frame
		assert(room.match_node.arena.player == room.match_node.arena.actors[1 if guest else 0])
		assert(room.match_node.arena.actors.size() == 2)
		while countdown(room.match_node) > 0.0 and check_time():
			await process_frame
		var before: Vector3 = room.match_node.arena.player.position
		if guest and game != 0:
			# Exercise the actual command RPC, independent of window focus.
			room.set_physics_process(false)
			for i in 25:
				room.command.rpc_id(1, room.generation, Vector2(0, -1), 0.0, 0.0, 0)
				await create_timer(0.04).timeout
			assert(room.match_node.arena.player.position.distance_to(before) > 0.1)
			room.set_physics_process(true)
		else:
			await create_timer(2.0).timeout
		# The room moves on by itself: lettering, points and the ranking in the lobby.
		while not room.match_node.finished and check_time():
			await process_frame
		# The knives finish the last movement before the lettering.
		while not room.match_node.arena.hud.result.visible and room.points == null and check_time():
			await process_frame
		assert(room.points == null and room.match_node.arena.hud.result.list == null)
		while room.points == null and check_time():
			await process_frame
		var rows: Array = room.points.get_child(0).rows
		assert(rows.size() == 2 and not room.match_node.arena.hud.result.visible)
		assert(rows.map(func(row): return row.name).has("Guest") and rows.map(func(row): return row.name).has("Host"))
		var own: Dictionary = rows.filter(func(row): return row.seat == (1 if guest else 0))[0]
		total += own.points
		while room.ranking.is_empty() and check_time():
			await process_frame
		assert(not room.playing and room.points == null)
		var standing: Dictionary = room.ranking[0].filter(func(row): return row.seat == own.seat)[0]
		assert(standing.total == total and standing.gained == own.points)
		assert(room.ranking[1] == turn + 1 and room.ranking[2] == 5)
		print("PASS: network game ", game, " guest=", guest, " place=", own.place, " points=", own.points, " total=", total)
		while not room.lobby.visible and check_time():
			await process_frame
	# A championship visits every country once, with one of the two maps of Australia.
	for game in [0, 1, 4, 5]:
		assert(drawn.count(game) == 1)
	assert(drawn.count(2) + drawn.count(3) == 1)
	print("TEST_RESULT: PASS")
	quit()
# Nobody can move before the match begins.
func countdown(game_match: Node) -> float:
	if game_match.game == 1:
		return game_match.arena.countdown_left
	return game_match.arena.race.countdown if game_match.is_kangaroo() else 0.0

func check_time() -> bool:
	if Time.get_ticks_msec() > deadline:
		push_error("Network test timed out")
		quit(1)
		return false
	return true
