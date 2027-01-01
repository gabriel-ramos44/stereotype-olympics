extends SceneTree
## Settings in the main menu and in a pause: what they change, what is kept and where Esc goes.
const Settings = preload("res://scripts/settings.gd")
const Pause = preload("res://scripts/ui/practice_pause.gd")
const FILE := "user://test_settings.cfg"

func _initialize() -> void:
	call_deferred("run")

func press(value: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = value
		event.physical_keycode = value
		event.pressed = down
		root.push_input(event)
	await process_frame

func capture(id: String) -> void:
	await create_timer(0.3).timeout
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/settings-%s.png" % id)

func forget() -> void:
	Settings.loaded = false
	Settings.set_volume(1.0)
	Settings.set_mouse_speed(1.0)
	Settings.fullscreen = false

func run() -> void:
	Settings.path = FILE
	DirAccess.remove_absolute(FILE)
	forget()
	var room: Node = load("res://scenes/multiplayer.tscn").instantiate()
	room.use_steam = false
	room.memory_path = ""
	root.add_child(room)
	current_scene = room
	await process_frame
	var menu = room.menu
	assert(menu.choices.map(func(item): return item.text) == ["Create Room", "Join Room", "Offline Practice", "Settings", "Quit"])
	assert(root.get_visible_rect().encloses(Rect2(menu.choices[4].global_position, menu.choices[4].size)))
	await capture("main")
	menu.choices[3].pressed.emit()
	var page = menu.page
	assert(page.is_visible_in_tree() and not menu.home.visible and page.list.buttons[0].has_focus())
	assert(page.sliders.map(func(item): return item.value) == [100.0, 100.0])
	await capture("menu")
	for i in 4:
		await press(KEY_LEFT)
	assert(is_equal_approx(Settings.volume, 0.8) and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.8))
	await press(KEY_DOWN)
	for i in 10:
		await press(KEY_RIGHT)
	assert(is_equal_approx(Settings.mouse_speed, 1.5))
	await press(KEY_ESCAPE)
	assert(menu.home.visible and not page.visible and menu.choices[3].has_focus())
	# A new game reads the same choices.
	forget()
	Settings.open()
	assert(is_equal_approx(Settings.volume, 0.8) and is_equal_approx(Settings.mouse_speed, 1.5) and not Settings.fullscreen)
	Settings.set_volume(0.0)
	assert(AudioServer.is_bus_mute(0))
	Settings.set_volume(1.0)
	assert(not AudioServer.is_bus_mute(0))
	room.free()
	await process_frame
	# In a pause, Esc leaves the settings first and only then the pause.
	var arena: Node = load("res://scenes/kangaroo_course.tscn").instantiate()
	root.add_child(arena)
	await create_timer(0.4).timeout
	await press(KEY_ESCAPE)
	assert(paused)
	var sidebar = arena.get_children().filter(func(child): return child is Pause)[0].sidebar
	assert(sidebar.list.buttons.map(func(item): return item.text) == ["Resume", "Restart", "Settings", "Main Menu"])
	await capture("pause")
	sidebar.list.buttons[2].pressed.emit()
	assert(sidebar.page.visible and not sidebar.list.visible and sidebar.title.text == "Settings")
	await capture("pause-page")
	await press(KEY_ESCAPE)
	assert(paused and sidebar.visible and sidebar.list.visible and sidebar.title.text == "Paused" and sidebar.list.buttons[2].has_focus())
	await press(KEY_ESCAPE)
	assert(not paused and not sidebar.visible)
	arena.free()
	# The longest pause still fits.
	var street: Node = load("res://scenes/street_crossing.tscn").instantiate()
	root.add_child(street)
	street.start()
	await create_timer(1.0).timeout # The instructions slide away.
	street.pause()
	await capture("pause-street")
	var side = street.hud.sidebar
	assert(root.get_visible_rect().encloses(side.list.bounds()) and side.help.position.y + side.help.get_minimum_size().y <= 696.0)
	assert(side.list.buttons[2].text == "Bots: On" and side.list.buttons[3].text == "Settings")
	street.free()
	# The same mouse movement turns further.
	var knives: Node = load("res://scenes/knife_step.tscn").instantiate()
	root.add_child(knives)
	await create_timer(1.0).timeout # Its sky is still being drawn before that.
	var turned := []
	for speed in [1.0, 2.0]:
		Settings.set_mouse_speed(speed)
		var before: float = knives.player.rotation.y
		knives.player.look(Vector2(100, 0))
		turned.append(angle_difference(before, knives.player.rotation.y))
	assert(absf(turned[0]) > 0.1 and is_equal_approx(turned[1], turned[0] * 2.0))
	knives.free()
	DirAccess.remove_absolute(FILE)
	print("TEST_RESULT: PASS")
	quit()
