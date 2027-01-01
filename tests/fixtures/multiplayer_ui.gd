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

func until(condition: Callable) -> void:
	var limit := Time.get_ticks_msec()+15000
	while not condition.call():
		assert(Time.get_ticks_msec() < limit,"Timed out")
		await process_frame

func entries(room: Node) -> Array:
	return room.lobby.list.get_children().filter(func(item): return item is Button).map(func(item): return item.text)

func run() -> void:
	var room: Node = load("res://scenes/multiplayer.tscn").instantiate()
	room.use_steam = false
	room.memory_path = ""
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
	var members := {}
	for i in 6:
		members[i+1] = {"name": ["Gabriel","Alex","Sam","Jamie","Taylor","Jordan"][i], "seat": i, "look": i, "ready": i > 0}
	room.room_updated("K7M4PX",1,members)
	await until(func(): return room.lobby.visible)
	await capture("lobby")
	assert(room.stage.visible and not room.stadium.visible)
	assert(entries(room) == ["Ready","Copy Code","Leave Room"] and room.lobby.first.has_focus())
	members[1].ready = true
	room.room_updated("K7M4PX",1,members)
	await capture("lobby-ready")
	assert(entries(room) == ["Start","Not Ready","Copy Code","Leave Room"])
	room.room_updated("K7M4PX",2,members)
	assert(entries(room) == ["Not Ready","Copy Code","Leave Room"])
	# Someone in the middle leaves: the others keep their lanes and colours.
	members.erase(3)
	room.room_updated("K7M4PX",1,members)
	assert(room.stage.seats[2].athlete == null and room.stage.seats[3].title.text == "Jamie")
	root.size = Vector2i(900,600)
	await capture("resize")
	assert(root.get_visible_rect().encloses(room.lobby.list.bounds()))
	root.size = Vector2i(1280,720)
	# The draw plays before the match opens, and returning rebuilds the lobby.
	room.load_match(1,4,6,[0,1,3,4,5],0,0,{0: "Gabriel", 1: "Alex", 3: "Jamie", 4: "Taylor", 5: "MaximilianAlexander12345"},[3,77,[0]])
	assert(not room.ui.visible)
	await create_timer(3.6).timeout
	await capture("draw")
	await until(func(): return room.is_briefing())
	assert(room.match_node == null and room.briefing.loading)
	room.briefing.button.pressed.emit()
	await until(func(): return not room.briefing.loading)
	assert(is_instance_valid(room.match_node))
	assert(room.stage == null and room.stadium == null)
	assert(room.is_briefing() and room.briefing.button.has_focus())
	room.show_briefed(1,[1,5])
	await capture("briefing")
	await key(KEY_ESCAPE)
	assert(is_instance_valid(room.overlay) and not room.briefing.side.visible)
	await capture("briefing-menu")
	await key(KEY_ESCAPE)
	assert(room.briefing.side.visible and room.briefing.button.has_focus())
	room.begin_match(1)
	assert(not room.is_briefing())
	await capture("match")
	room.show_points(1,[[0,1,10,25.4],[5,2,7,31.0],[1,3,5,40.2],[4,4,3,61.0],[3,5,1,-1]])
	await create_timer(1.0).timeout
	assert(room.points != null and room.describe(25.4) == "0:25" and room.describe(-1) == "DNF")
	await capture("points")
	for member in members.values():
		member.ready = false
	var rows := []
	for i in 5:
		var seat: int = [0,5,1,4,3][i]
		rows.append({"place": i+1, "name": members[seat+1].name, "seat": seat, "gained": [10,7,5,3,1][i], "total": [17,14,11,8,6][i]})
	room.room_updated("K7M4PX",1,members,[rows,2,5])
	assert(room.points == null and room.match_node == null)
	await create_timer(3.4).timeout
	assert(not room.lobby.visible)
	await capture("ranking")
	await until(func(): return room.lobby.visible)
	assert(room.ranking.is_empty())
	assert(room.match_node == null and entries(room) == ["Ready","Copy Code","Leave Room"])
	await capture("lobby-again")
	room.quit_room("The host left the room.")
	await until(func(): return is_instance_valid(room.menu) and room.menu.is_visible_in_tree())
	assert(room.stage == null and room.status.text == "The host left the room.")
	await capture("left")
	room.menu.close_form()
	room.menu.choices[2].pressed.emit()
	await key(KEY_DOWN)
	await key(KEY_ENTER)
	await create_timer(0.5).timeout
	assert(current_scene.scene_file_path == "res://scenes/india.tscn")
	assert(not is_instance_valid(room))
	print("TEST_RESULT: PASS")
	quit()

