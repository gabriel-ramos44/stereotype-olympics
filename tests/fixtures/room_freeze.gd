extends SceneTree
## Three separate processes, --role=host, guest or leaver, against a room server with --limit=60 --stall.
## The leaver really freezes: while loading, for a moment in the match, and then past the limit.
const LOADING_FREEZE := 13000
const SHORT_FREEZE := 6000
const LONG_FREEZE := 16000
var room: Node
var role := ""
var code_path := ""
var deadline := 0

func _initialize() -> void:
	call_deferred("run")

func until(condition: Callable) -> void:
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			push_error("Freeze test timed out")
			assert(false)
			quit(1)
			return
		await process_frame

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--role="):
			role = argument.trim_prefix("--role=")
		elif argument.begins_with("--code-file="):
			code_path = argument.trim_prefix("--code-file=")
	deadline = Time.get_ticks_msec() + 150000
	room = load("res://scenes/multiplayer.tscn").instantiate()
	root.add_child(room)
	room.auto_host_local = false
	var code := ""
	if role != "host":
		await until(func(): return FileAccess.file_exists(code_path) and FileAccess.get_file_as_string(code_path).strip_edges().length() == 6)
		code = FileAccess.get_file_as_string(code_path).strip_edges()
	if role == "leaver":
		await create_timer(2.0).timeout # The guest takes the second seat.
	room.menu.choices[0 if code.is_empty() else 1].pressed.emit()
	room.nickname.text = role
	room.address.text = "127.0.0.1:27821"
	room.code.text = code
	room.menu.confirm.pressed.emit()
	await until(func(): return not room.room_code.is_empty())
	if role == "host":
		var file := FileAccess.open(code_path, FileAccess.WRITE)
		file.store_string(room.room_code)
		file.close()
	await until(func(): return room.local_room.size() == 3 and is_instance_valid(room.lobby) and room.lobby.visible)
	room.mark_ready.rpc_id(1, true)
	if role == "host":
		await until(func(): return room.can_start(room.local_room))
		room.request_start.rpc_id(1)
	await until(func(): return room.is_briefing())
	if role == "leaver":
		assert(room.briefing.loading)
		OS.delay_msec(LOADING_FREEZE)
	await until(func(): return not room.briefing.loading)
	room.briefing.button.pressed.emit()
	await until(func(): return room.playing)
	assert(room.absent.is_empty(), "A slow computer is not dropped while it loads")
	print("PASS: loaded ", room.current_game, " ", role)
	var start := Time.get_ticks_msec()
	if role == "leaver":
		OS.delay_msec(SHORT_FREEZE)
		await create_timer(2.0).timeout
		assert(room.playing and room.connected, "A short failure keeps the player")
		OS.delay_msec(LONG_FREEZE)
		await until(func(): return not room.connected)
		await until(func(): return is_instance_valid(room.menu) and room.menu.form.visible)
		assert(room.menu.confirm.text == "Reconnect")
	else:
		await create_timer(SHORT_FREEZE / 1000.0 + 1.5).timeout
		assert(room.absent.is_empty() and room.playing)
		await until(func(): return room.absent == [2])
		var noticed := (Time.get_ticks_msec() - start - SHORT_FREEZE - 2000) / 1000.0
		print("NOTICED after ", noticed, " s")
		assert(room.playing and noticed > 9.0 and noticed < 12.5)
		# Now the server goes silent, as when the local connection fails.
		start = Time.get_ticks_msec()
		await until(func(): return not room.connected)
		noticed = (Time.get_ticks_msec() - start - 3000) / 1000.0
		print("NOTICED the server after ", noticed, " s")
		assert(noticed > 8.5 and noticed < 12.5)
		await until(func(): return is_instance_valid(room.menu) and room.menu.form.visible)
		assert(room.menu.confirm.text == "Reconnect")
	print("TEST_RESULT: PASS")
	quit()
