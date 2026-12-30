extends SceneTree
func _initialize() -> void:
	call_deferred("run")

func capture(id: String) -> void:
	await create_timer(0.23).timeout
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://tests/multiplayer-" + id + ".png") == OK)

func key(value: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = value
		event.pressed = down
		root.push_input(event)
		await process_frame

func run() -> void:
	var room: Node = load("res://scenes/multiplayer.tscn").instantiate()
	root.add_child(room)
	current_scene = room
	var menu = room.menu
	await capture("main")
	assert(menu.choices[0].has_focus())
	await key(KEY_ENTER)
	assert(menu.form.visible and not room.code.is_visible_in_tree())
	room.nickname.text = "Player"
	await capture("create")
	await key(KEY_ESCAPE)
	assert(menu.choices[0].has_focus())
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	assert(room.code.is_visible_in_tree() and room.nickname.text == "Player")
	menu.confirm.pressed.emit()
	assert(room.status.visible and room.code.has_focus() and not room.connected)
	await capture("join")
	await key(KEY_ESCAPE)
	assert(menu.choices[1].has_focus())
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	assert(menu.first_game.has_focus())
	await capture("practice")
	await key(KEY_ESCAPE)
	assert(menu.choices[2].has_focus())
	root.size = Vector2i(960,540)
	await capture("small")
	room.room_code = "K7M4PX"
	room.owner_id = 1
	room.local_room = {1: "Gabriel", 2: "Alex", 3: "Sam", 4: "Jamie", 5: "Taylor", 6: "Jordan"}
	room.current_size = 3
	room.show_lobby()
	await capture("lobby")
	assert(not room.game_picker.disabled)
	room.owner_id = 2
	room.show_lobby()
	assert(room.game_picker.disabled and room.size_picker.disabled and room.bots_picker.disabled)
	root.size = Vector2i(900, 600)
	await capture("resize")
	assert(root.get_visible_rect().encloses(room.panel.get_global_rect()))
	room.show_main()
	await process_frame
	room.menu.choices[2].pressed.emit()
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	await create_timer(0.5).timeout
	assert(current_scene.scene_file_path == "res://scenes/india.tscn")
	assert(not is_instance_valid(room))
	print("TEST_RESULT: PASS")
	quit()

