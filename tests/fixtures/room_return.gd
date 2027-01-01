extends SceneTree
## Three separate processes, --role=host, guest or leaver, against a room server.
## The leaver drops out during a match and during the instructions, and comes back each time.
const MEMORY := "user://test_last_room.dat"
var room: Node
var role := ""
var code_path := ""
var deadline := 0
var total := 0

func _initialize() -> void:
	call_deferred("run")

func until(condition: Callable) -> void:
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			push_error("Return test timed out")
			assert(false)
			quit(1)
			return
		await process_frame

func enter(code: String) -> void:
	room.menu.choices[0 if code.is_empty() else 1].pressed.emit()
	room.nickname.text = role
	room.address.text = "127.0.0.1:27821"
	room.code.text = code
	room.menu.confirm.pressed.emit()

func open_room() -> void:
	room = load("res://scenes/multiplayer.tscn").instantiate()
	if role == "leaver":
		room.memory_path = MEMORY
	root.add_child(room)
	room.auto_host_local = false

## Drops the connection and enters the same room again while the others still play.
## The server has not noticed the silent drop yet. Otherwise the whole game closes and opens again.
func come_back(code: String, silent := false) -> void:
	var lost: MultiplayerPeer = room.multiplayer.multiplayer_peer
	if silent:
		room.multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
		room.on_server_lost()
		assert(lost.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)
		assert(room.menu.form.visible and room.menu.confirm.text == "Reconnect" and room.code.text == code)
		await create_timer(0.5).timeout
		room.menu.confirm.pressed.emit()
	else:
		lost.close()
		root.remove_child(room)
		room.free()
		await create_timer(0.5).timeout
		open_room()
		room.token = "another process"
		assert(room.menu.home.visible and room.code.text == code)
		room.menu.resume.pressed.emit()
		assert(room.nickname.text == role)
	await until(func(): return room.menu.waiting)
	assert(room.room_code.is_empty() and room.status.visible and not room.status.text.is_empty())
	# Giving up and trying again is allowed.
	room.menu.back.pressed.emit()
	await until(func(): return not room.connected and not room.menu.waiting)
	await create_timer(0.5).timeout
	room.menu.resume.pressed.emit()
	await until(func(): return room.room_code == code)
	assert(room.local_room[room.multiplayer.get_unique_id()].seat == 2, "The same colour")
	assert(room.ranking.is_empty())

func start(members: int) -> void:
	await until(func(): return room.local_room.size() == members and is_instance_valid(room.lobby) and room.lobby.visible)
	room.mark_ready.rpc_id(1, true)
	if role == "host":
		await until(func(): return room.can_start(room.local_room))
		room.request_start.rpc_id(1)
	await until(func(): return room.is_briefing() and not room.briefing.loading)

func play() -> void:
	room.briefing.button.pressed.emit()
	await until(func(): return room.playing)

func finish(players: int, listed: int) -> void:
	await until(func(): return room.points != null)
	var rows: Array = room.points.get_child(0).rows
	assert(rows.size() == players)
	var seat: int = room.loaded_slot
	total += rows.filter(func(row): return row.seat == seat)[0].points
	await until(func(): return not room.ranking.is_empty())
	assert(room.ranking[0].size() == listed)
	assert(room.ranking[0].filter(func(row): return row.seat == seat)[0].total == total)

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--role="):
			role = argument.trim_prefix("--role=")
		elif argument.begins_with("--code-file="):
			code_path = argument.trim_prefix("--code-file=")
	deadline = Time.get_ticks_msec() + 280000
	if FileAccess.file_exists(MEMORY) and role == "leaver":
		DirAccess.remove_absolute(MEMORY)
	open_room()
	assert(room.menu.resume == null)
	var code := ""
	if role != "host":
		await until(func(): return FileAccess.file_exists(code_path) and FileAccess.get_file_as_string(code_path).strip_edges().length() == 6)
		code = FileAccess.get_file_as_string(code_path).strip_edges()
	if role == "leaver":
		await create_timer(2.0).timeout # The guest takes the second seat.
	enter(code)
	await until(func(): return not room.room_code.is_empty())
	code = room.room_code
	if role == "host":
		var file := FileAccess.open(code_path, FileAccess.WRITE)
		file.store_string(code)
		file.close()

	# Everybody plays, so the leaver has points to lose.
	await start(3)
	await play()
	await finish(3, 3)
	assert(total > 0, "There are points to keep")
	print("PASS: full match ", room.current_game, " ", role, " total=", total)

	# Out in the middle of a match.
	await start(3)
	await play()
	if role == "leaver":
		await come_back(code, true)
	else:
		await until(func(): return room.absent == [2])
		assert(room.playing and is_instance_valid(room.match_node))
		await finish(2, 3)
	print("PASS: left the match ", room.current_game, " ", role, " total=", total)

	# Out during the instructions, without marking Ready.
	await start(3)
	if role == "leaver":
		await come_back(code)
	else:
		await play()
		assert(room.absent == [2] and not room.roster.has(2))
		await finish(2, 3)
	print("PASS: left the instructions ", room.current_game, " ", role, " total=", total)

	# The points are still there in the next ranking.
	await start(3)
	await play()
	await finish(3, 3)
	print("PASS: back with the points ", room.current_game, " ", role, " total=", total)

	# The last one left does not play alone.
	await start(3)
	await play()
	if role == "host":
		await until(func(): return not room.playing and room.local_room.size() == 1)
		assert(room.ranking.is_empty() and room.match_node == null)
	else:
		room.quit_room()
		assert(room.menu.resume == null and (role != "leaver" or not FileAccess.file_exists(MEMORY)))
		await create_timer(0.5).timeout
	print("TEST_RESULT: PASS")
	quit()
