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
	deadline = Time.get_ticks_msec() + 150000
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
	for game in range(5):
		if not guest:
			room.request_start.rpc_id(1, game, 1, true)
		while (not room.playing or room.current_game != game) and check_time():
			await process_frame
		while not room.match_node.snapshot_received and check_time():
			await process_frame
		assert(room.match_node.arena.player == room.match_node.arena.actors[1 if guest else 0])
		assert(room.match_node.arena.actors.size() == 2)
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
		print("PASS: network game ", game, " guest=", guest)
		if not guest:
			room.request_lobby.rpc_id(1, room.generation)
		while room.playing and check_time():
			await process_frame
		await create_timer(0.25).timeout
	print("TEST_RESULT: PASS")
	quit()
func check_time() -> bool:
	if Time.get_ticks_msec() > deadline:
		push_error("Network test timed out")
		quit(1)
		return false
	return true
