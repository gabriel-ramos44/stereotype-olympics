extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var room: Node = load("res://scenes/multiplayer.tscn").instantiate()
	root.add_child(room)
	room.menu.choices[0].pressed.emit()
	room.nickname.text = "Local Host"
	room.address.text = "127.0.0.1:27822"
	room.menu.confirm.pressed.emit()
	var start := Time.get_ticks_msec()
	while room.room_code.is_empty():
		if Time.get_ticks_msec() - start > 15000:
			push_error("Could not create local room: %s" % room.status.text)
			quit(1)
			return
		await process_frame
	assert(room.room_code.length() == 6)
	assert(room.local_server_pid > 0)
	print("PASS: automatic local server and room code")
	root.remove_child(room)
	room.free()
	print("TEST_RESULT: PASS")
	quit()
