extends Node
## One private playtest room per server process. The room owner is always a client.
const Match = preload("res://scripts/multiplayer/network_match.gd")
const PORT := 27820
const VERSION := 1
const SPORTS = preload("res://scripts/ui/sports_theme.gd")
const Menu = preload("res://scripts/ui/festival_menu.gd")
const GAMES := ["Candid Commute", "India", "Kangaroo - Outback", "Kangaroo - Circuit", "Street Crossing"]
var server := false
var peers := {}
var room_code := ""
var owner_id := 0
var generation := 0
var match_node: Node
var ready_peers := {}
var playing := false
var loading := false
var elapsed := 0.0
var last_input := []
var local_room := {}
var ui: CanvasLayer
var menu: Menu
var stadium: Node3D
var panel: VBoxContainer
var address: LineEdit
var nickname: LineEdit
var code: LineEdit
var status: Label
var game_picker: OptionButton
var size_picker: OptionButton
var bots_picker: CheckButton
var overlay: CanvasLayer
var local_menu_open := false
var suppress_mouse_until_release := true
var pending_create := false
var pending_name := ""
var pending_code := ""
var current_game := 0
var current_size := 1
var fill_bots := true
var loaded_slot := 0
var connected := false
var server_sequence := 0
var received_sequence := -1
var received_parts := {}
var loading_at := 0
var endpoint_saved := ""
var local_server_pid := -1
var auto_host_local := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	if "--room-server" in args:
		server = true
		var port := PORT
		for argument in args:
			if argument.begins_with("--port="):
				port = int(argument.trim_prefix("--port="))
		var peer := ENetMultiplayerPeer.new()
		var error := peer.create_server(port, 16)
		if error != OK:
			push_error("Room server could not listen: %s" % error)
			get_tree().quit(1)
			return
		multiplayer.multiplayer_peer = peer
		multiplayer.peer_disconnected.connect(on_peer_left)
		print("ROOM_SERVER_READY: ", port)
	else:
		multiplayer.connected_to_server.connect(on_connected)
		multiplayer.connection_failed.connect(on_connection_failed)
		multiplayer.server_disconnected.connect(on_server_lost)
		show_main()

func create_root() -> Control:
	if is_instance_valid(ui):
		ui.queue_free()
	if not is_instance_valid(stadium) and DisplayServer.get_name() != "headless":
		stadium = preload("res://scenes/festival_stadium.tscn").instantiate()
		add_child(stadium)
	ui = CanvasLayer.new()
	ui.layer = 20
	add_child(ui)
	var root := Control.new()
	ui.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = SPORTS.festival_theme()
	style_fields(root.theme)
	return root

func create_panel() -> VBoxContainer:
	var root := create_root()
	SPORTS.backdrop(root)
	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 740
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	card.add_child(box)
	return box

func style_fields(theme: Theme) -> void:
	var normal := SPORTS.festival_panel(Color("e9e2d7"), 10)
	normal.shadow_size = 0
	normal.set_content_margin_all(10)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.set_border_width_all(2)
	focus.border_color = SPORTS.FESTIVAL_TEAL
	theme.set_stylebox("normal", "LineEdit", normal)
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_color("font_color", "LineEdit", SPORTS.FESTIVAL_INK)
	theme.set_color("font_placeholder_color", "LineEdit", Color("53677b"))
	theme.set_color("caret_color", "LineEdit", SPORTS.FESTIVAL_INK)
	for state in ["normal", "hover", "pressed", "disabled"]:
		theme.set_stylebox(state, "OptionButton", normal if state in ["normal", "disabled"] else focus)
		theme.set_color("font_color" if state == "normal" else "font_%s_color" % state, "OptionButton", SPORTS.FESTIVAL_INK)

func label(text_value: String, heading := false) -> Label:
	var item := Label.new()
	item.text = text_value
	if heading:
		SPORTS.heading(item, 36)
	panel.add_child(item)
	return item

func button(title: String, action: Callable, secondary := false) -> Button:
	var result := Button.new()
	result.text = title
	if secondary:
		for state in ["normal", "hover", "pressed"]:
			var style := SPORTS.festival_panel(Color("e9e2d7") if state == "normal" else Color("d6e7df"), 12)
			style.shadow_size = 0
			style.set_content_margin_all(10)
			result.add_theme_stylebox_override(state, style)
	panel.add_child(result)
	result.pressed.connect(action)
	return result

func show_main(message := "") -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var root := create_root()
	menu = Menu.new()
	root.add_child(menu)
	var default_endpoint := OS.get_environment("STEREOTYPE_SERVER") if OS.has_environment("STEREOTYPE_SERVER") else str(ProjectSettings.get_setting("network/room_server_address", "127.0.0.1"))
	menu.setup(GAMES, pending_name, endpoint_saved if not endpoint_saved.is_empty() else default_endpoint, pending_code)
	menu.room_requested.connect(connect_room)
	menu.practice_requested.connect(func(i: int): get_tree().change_scene_to_file(Match.SCENES[i]))
	nickname = menu.nickname
	address = menu.address
	code = menu.code
	status = menu.status
	if not message.is_empty():
		menu.open_form(pending_create, message)

func connect_room(create: bool) -> void:
	if connected:
		return
	pending_name = nickname.text.strip_edges().left(24)
	pending_code = code.text.strip_edges().to_upper()
	if pending_name.is_empty() or (not create and pending_code.length() != 6):
		status.show()
		status.text = tr("Enter a nickname.") if pending_name.is_empty() else tr("Enter a six-character room code.")
		if pending_name.is_empty():
			nickname.grab_focus()
		else:
			code.grab_focus()
		return
	endpoint_saved = address.text.strip_edges()
	var endpoint := endpoint_saved
	var port := PORT
	if endpoint.count(":") == 1:
		port = int(endpoint.get_slice(":", 1))
		endpoint = endpoint.get_slice(":", 0)
	if endpoint.is_empty() or port <= 0 or port > 65535:
		status.show()
		status.text = tr("Enter a valid server address.")
		address.grab_focus()
		return
	pending_create = create
	menu.set_busy(true)
	connected = true
	status.show()
	status.text = tr("Connecting...")
	if auto_host_local and create and endpoint in ["127.0.0.1", "localhost"] and (local_server_pid <= 0 or not OS.is_process_running(local_server_pid)):
		var probe := ENetMultiplayerPeer.new()
		if probe.create_server(port, 1) == OK:
			probe.close()
			var arguments := PackedStringArray(["--headless"])
			if OS.has_feature("editor"):
				arguments.append_array(["--path", ProjectSettings.globalize_path("res://")])
			arguments.append_array(["--", "--room-server", "--port=%d" % port])
			local_server_pid = OS.create_process(OS.get_executable_path(), arguments)
			if local_server_pid < 0:
				leave(tr("Could not start the local server."))
				return
			status.text = tr("Starting local server...")
			await get_tree().create_timer(1.5).timeout
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(endpoint, port) != OK:
		status.show()
		status.text = tr("Could not connect to server.")
		menu.set_busy(false)
		connected = false
		return
	multiplayer.multiplayer_peer = peer
	connected = true
	status.show()
	status.text = tr("Connecting...")

func on_connected() -> void:
	request_room.rpc_id(1, VERSION, pending_create, pending_name, pending_code)

func on_connection_failed() -> void:
	leave(tr("Could not connect to server."))

func on_server_lost() -> void:
	leave(tr("Connection to server lost."))

@rpc("any_peer", "call_remote", "reliable")
func request_room(version: int, create: bool, player_name: String, supplied_code: String) -> void:
	if not server:
		return
	var id := multiplayer.get_remote_sender_id()
	if peers.has(id):
		return
	player_name = player_name.strip_edges().left(24)
	if version != VERSION or player_name.is_empty():
		reject.rpc_id(id, tr("Incompatible game version or invalid name."))
		return
	if create:
		if not room_code.is_empty():
			reject.rpc_id(id, tr("A room is already open on this test server."))
			return
		room_code = generate_code()
		owner_id = id
	elif supplied_code != room_code or room_code.is_empty():
		reject.rpc_id(id, tr("Room code not found."))
		return
	if playing or loading or peers.size() >= 6:
		reject.rpc_id(id, tr("Room is full or a game is in progress."))
		return
	peers[id] = player_name
	print("ROOM_MEMBER_COUNT: ", peers.size())
	broadcast_room()

func generate_code() -> String:
	const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
	var result := ""
	for byte in Crypto.new().generate_random_bytes(6):
		result += ALPHABET[byte % ALPHABET.length()]
	return result

@rpc("authority", "call_remote", "reliable")
func reject(message: String) -> void:
	leave(message)

func broadcast_room() -> void:
	for id in peers:
		room_updated.rpc_id(id, room_code, owner_id, peers, current_game, current_size, fill_bots)

@rpc("authority", "call_remote", "reliable")
func room_updated(value: String, host: int, members: Dictionary, game: int, size: int, bots: bool) -> void:
	room_code = value
	owner_id = host
	local_room = members
	current_game = game
	current_size = size
	fill_bots = bots
	if not is_instance_valid(match_node):
		show_lobby()

func show_lobby() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	panel = create_panel()
	panel.add_child(SPORTS.stripes())
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 20)
	panel.add_child(header)
	var heading := label(tr("Private Room"), true)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.reparent(header)
	var pin := label(room_code, true)
	pin.add_theme_color_override("font_color", SPORTS.FESTIVAL_TEAL)
	pin.reparent(header)
	var copy := button(tr("Copy Code"), func(): DisplayServer.clipboard_set(room_code), true)
	copy.reparent(header)
	copy.grab_focus()
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 32)
	panel.add_child(columns)
	var roster := VBoxContainer.new()
	var settings := VBoxContainer.new()
	for section in [roster, settings]:
		section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		section.add_theme_constant_override("separation", 8)
		columns.add_child(section)
		var caption := Label.new()
		caption.text = tr("Players") if section == roster else tr("Match settings")
		SPORTS.heading(caption, 21)
		section.add_child(caption)
	for id in local_room:
		var member := Label.new()
		member.text = tr("%s (Host)") % local_room[id] if id == owner_id else str(local_room[id])
		member.tooltip_text = member.text
		member.mouse_filter = Control.MOUSE_FILTER_PASS
		member.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		member.custom_minimum_size.x = 180
		member.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		roster.add_child(member)
	var is_host := multiplayer.get_unique_id() == owner_id
	game_picker = OptionButton.new()
	for game in GAMES:
		game_picker.add_item(tr(game))
	game_picker.select(current_game)
	game_picker.disabled = not is_host
	settings.add_child(game_picker)
	size_picker = OptionButton.new()
	for size in range(1, 4):
		size_picker.add_item(tr("%d vs %d") % [size, size], size)
	size_picker.select(maxi(current_size, ceili(local_room.size() / 2.0)) - 1)
	size_picker.disabled = not is_host
	settings.add_child(size_picker)
	bots_picker = CheckButton.new()
	bots_picker.text = tr("Fill empty seats with bots")
	bots_picker.button_pressed = fill_bots
	bots_picker.disabled = not is_host
	settings.add_child(bots_picker)
	game_picker.item_selected.connect(func(index: int): bots_picker.disabled = not is_host or index in [2, 3])
	if current_game in [2, 3]:
		bots_picker.disabled = true
	if is_host:
		game_picker.item_selected.connect(func(_index: int): send_settings())
		size_picker.item_selected.connect(func(_index: int): send_settings())
		bots_picker.toggled.connect(func(_value: bool): send_settings())
		button(tr("Start Game"), func(): request_start.rpc_id(1, game_picker.selected, size_picker.get_selected_id(), bots_picker.button_pressed))
	else:
		label(tr("Waiting for the host to start..."))
	button(tr("Leave Room"), leave.bind(""), true).flat = true
	status = label("")
	status.hide()

func send_settings() -> void:
	request_settings.rpc_id(1, game_picker.selected, size_picker.get_selected_id(), bots_picker.button_pressed)

@rpc("any_peer", "call_remote", "reliable")
func request_settings(game: int, size: int, bots: bool) -> void:
	if not server or multiplayer.get_remote_sender_id() != owner_id or playing or loading:
		return
	if game < 0 or game >= GAMES.size() or size < 1 or size > 3:
		return
	current_game = game
	current_size = maxi(size, ceili(peers.size() / 2.0))
	fill_bots = bots
	broadcast_room()

@rpc("any_peer", "call_remote", "reliable")
func request_start(game: int, size: int, bots: bool = true) -> void:
	if not server or multiplayer.get_remote_sender_id() != owner_id or playing or loading:
		return
	if game < 0 or game >= GAMES.size() or size < 1 or size > 3 or peers.size() > size * 2:
		notice.rpc_id(owner_id, tr("Choose enough seats for everyone."))
		return
	if peers.size() < 2 and not bots and game in [1, 4]:
		notice.rpc_id(owner_id, tr("Invite another player or enable bots."))
		return
	current_game = game
	current_size = size
	fill_bots = bots
	print("ROOM_LOADING: ", game)
	generation += 1
	loading = true
	loading_at = Time.get_ticks_msec()
	ready_peers.clear()
	var seats := {}
	var i := 0
	for id in peers:
		seats[id] = i / 2 + (i % 2) * size
		i += 1
	var seat_names := {}
	if game == 0:
		for id in peers:
			seat_names[seats[id]] = peers[id]
	var appearance_seed := RandomNumberGenerator.new().randi_range(1,2147483647) if game==0 else 0
	for id in peers:
		load_match.rpc_id(id, generation, game, size, seats.values(), seats[id], fill_bots, appearance_seed, seat_names)
	match_node = Match.new()
	add_child(match_node)
	match_node.set_meta("seats", seats)
	match_node.setup(game, size, seats.values(), 0, true, fill_bots, appearance_seed)
	match_node.presentation_event.connect(broadcast_presentation)
	match_node.process_mode = Node.PROCESS_MODE_DISABLED

@rpc("authority", "call_remote", "reliable")
func notice(message: String) -> void:
	if is_instance_valid(status):
		status.show()
		status.text = message

@rpc("authority", "call_remote", "reliable")
func load_match(epoch: int, game: int, size: int, seats: Array, slot: int, bots: bool, appearance_seed: int, seat_names: Dictionary) -> void:
	generation = epoch
	current_game = game
	current_size = size
	loaded_slot = slot
	if is_instance_valid(ui):
		ui.hide()
	if is_instance_valid(stadium):
		remove_child(stadium)
		stadium.queue_free()
		stadium = null
	match_node = Match.new()
	add_child(match_node)
	match_node.setup(game, size, seats, slot, false, bots, appearance_seed)
	if game == 0:
		match_node.arena.hud.route.set_names(seat_names)
	wire_result_button()
	match_node.process_mode = Node.PROCESS_MODE_DISABLED
	match_loaded.rpc_id(1, epoch)

@rpc("any_peer", "call_remote", "reliable")
func match_loaded(epoch: int) -> void:
	if not server or not loading or epoch != generation or not peers.has(multiplayer.get_remote_sender_id()):
		return
	ready_peers[multiplayer.get_remote_sender_id()] = true
	print("ROOM_LOADED: ", ready_peers.size(), "/", peers.size())
	if ready_peers.size() == peers.size():
		loading = false
		playing = true
		match_node.process_mode = Node.PROCESS_MODE_INHERIT
		for id in peers:
			begin_match.rpc_id(id, generation)

@rpc("authority", "call_remote", "reliable")
func begin_match(epoch: int) -> void:
	if epoch != generation or not is_instance_valid(match_node):
		return
	playing = true
	match_node.process_mode = Node.PROCESS_MODE_INHERIT
	last_input.clear()
	received_sequence = -1
	received_parts.clear()
	local_menu_open = false
	show_game_menu(false)

@rpc("any_peer", "call_remote", "reliable")
func command(epoch: int, movement: Vector2, yaw: float, pitch: float, buttons: int) -> void:
	if server and playing and epoch == generation:
		var id := multiplayer.get_remote_sender_id()
		var seats: Dictionary = match_node.get_meta("seats")
		if peers.has(id) and seats.has(id):
			match_node.receive_input(seats[id], movement, yaw, pitch, buttons)

@rpc("authority", "call_remote", "unreliable_ordered")
func sync_state(epoch: int, sequence: int, part: int, count: int, raw_size: int, bytes: PackedByteArray) -> void:
	if not playing or epoch != generation or not is_instance_valid(match_node):
		return
	if sequence < received_sequence or count < 1 or count > 32 or part < 0 or part >= count or raw_size > 131072 or raw_size <= 0:
		return
	if sequence > received_sequence:
		received_sequence = sequence
		received_parts.clear()
	received_parts[part] = bytes
	if received_parts.size() == count:
		var compressed := PackedByteArray()
		for i in count:
			compressed.append_array(received_parts[i])
		var decoded: Variant = bytes_to_var(compressed.decompress(raw_size, FileAccess.COMPRESSION_FASTLZ))
		if decoded is Dictionary:
			match_node.apply_snapshot(decoded)
		received_parts.clear()

func broadcast_presentation(kind: String, data: Array) -> void:
	if playing:
		for id in peers:
			present_event.rpc_id(id, generation, kind, data)

@rpc("authority", "call_remote", "reliable")
func present_event(epoch: int, kind: String, data: Array) -> void:
	if playing and epoch == generation and is_instance_valid(match_node):
		match_node.apply_presentation_event(kind, data)

func send_state() -> void:
	var raw := var_to_bytes(match_node.snapshot())
	var compressed := raw.compress(FileAccess.COMPRESSION_FASTLZ)
	var count := ceili(compressed.size() / 1000.0)
	server_sequence += 1
	for part in count:
		var bytes := compressed.slice(part * 1000, mini((part + 1) * 1000, compressed.size()))
		for id in peers:
			sync_state.rpc_id(id, generation, server_sequence, part, count, raw.size(), bytes)

func _physics_process(delta: float) -> void:
	if server and loading and Time.get_ticks_msec() - loading_at > 60000:
		return_to_lobby()
	if not playing or not is_instance_valid(match_node):
		return
	elapsed += delta
	if server:
		if elapsed >= 0.05:
			elapsed = 0.0
			send_state()
		return
	var movement := Vector2.ZERO
	var buttons := 0
	var accepting_input: bool = not local_menu_open and not match_node.finished and DisplayServer.window_is_focused()
	if accepting_input:
		movement = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length()
		for key in [KEY_SPACE, KEY_SHIFT, KEY_CTRL, KEY_Q, KEY_E, KEY_ALT]:
			var index: int = [KEY_SPACE, KEY_SHIFT, KEY_CTRL, KEY_Q, KEY_E, KEY_ALT].find(key)
			if Input.is_physical_key_pressed(key):
				buttons |= 1 << index
		var left := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		var right := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		if not left and not right:
			suppress_mouse_until_release = false
		if not suppress_mouse_until_release:
			if left:
				buttons |= 64
			if right:
				buttons |= 128
	else:
		buttons = 256 # Cancel controls when the game window loses focus or opens a menu.
	match_node.preview_buttons(buttons)
	var packet := [movement, match_node.local_yaw, match_node.local_pitch, buttons]
	if elapsed >= 0.1 or last_input.is_empty() or buttons != last_input[3] or (elapsed >= 0.033 and packet != last_input):
		elapsed = 0.0
		last_input = packet
		command.rpc_id(1, generation, movement, match_node.local_yaw, match_node.local_pitch, buttons)

func _input(event: InputEvent) -> void:
	if server or not playing or not is_instance_valid(match_node):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			show_game_menu(not local_menu_open)
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_V and match_node.is_kangaroo() and not match_node.arena.lock_first_person:
			var arena: Node3D = match_node.arena
			arena.first_person = not arena.first_person
			arena.player.visual.visible = not arena.first_person
	elif not local_menu_open and event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		match_node.local_yaw = wrapf(match_node.local_yaw - event.relative.x * 0.003, -PI, PI)
		match_node.local_pitch = clampf(match_node.local_pitch - event.relative.y * 0.003, -0.65 if current_game == 1 else -1.2, 0.6 if current_game == 1 else 1.0)

func wire_result_button() -> void:
	if current_game in [2, 3]:
		return
	var hud: CanvasLayer = match_node.arena.hud
	var result: Button = hud.ready_button if current_game == 4 else hud.replay_button
	for connection in result.pressed.get_connections():
		result.pressed.disconnect(connection.callable)
	var host := multiplayer.get_unique_id() == owner_id
	hud.set_meta("online_result", true)
	result.text = tr("Return to Lobby") if host else tr("Waiting for Host")
	result.disabled = not host
	if host:
		result.pressed.connect(func(): request_lobby.rpc_id(1, generation))

func show_game_menu(open: bool) -> void:
	local_menu_open = open
	if not open:
		suppress_mouse_until_release = true
	if is_instance_valid(overlay):
		overlay.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open or current_game in [0, 4] or match_node.finished else Input.MOUSE_MODE_CAPTURED
	if not open:
		return
	overlay = CanvasLayer.new()
	overlay.layer = 30
	add_child(overlay)
	var root := Control.new()
	overlay.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = SPORTS.festival_theme()
	SPORTS.backdrop(root)
	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	center.add_child(card)
	panel = VBoxContainer.new()
	card.add_child(panel)
	panel.add_theme_constant_override("separation", 12)
	panel.add_child(SPORTS.stripes())
	label(tr("Online Room"), true)
	button(tr("Resume"), show_game_menu.bind(false)).grab_focus()
	if multiplayer.get_unique_id() == owner_id:
		button(tr("Return to Lobby"), func(): request_lobby.rpc_id(1, generation), true)
	button(tr("Leave Room"), leave.bind(""), true).flat = true

@rpc("any_peer", "call_remote", "reliable")
func request_lobby(epoch: int) -> void:
	if server and multiplayer.get_remote_sender_id() == owner_id and epoch == generation:
		return_to_lobby()

func return_to_lobby() -> void:
	playing = false
	loading = false
	clear_match()
	for id in peers:
		open_lobby.rpc_id(id)
	broadcast_room()

@rpc("authority", "call_remote", "reliable")
func open_lobby() -> void:
	playing = false
	clear_match()
	show_lobby()

func clear_match() -> void:
	if is_instance_valid(match_node):
		remove_child(match_node)
		match_node.queue_free()
		match_node = null
	if is_instance_valid(overlay):
		overlay.queue_free()
		overlay = null

func on_peer_left(id: int) -> void:
	if not peers.has(id):
		return
	peers.erase(id)
	if peers.is_empty():
		playing = false
		loading = false
		clear_match()
		room_code = ""
		owner_id = 0
		return
	if id == owner_id:
		owner_id = peers.keys()[0]
	if playing or loading:
		return_to_lobby()
	else:
		broadcast_room()

func _exit_tree() -> void:
	if local_server_pid > 0 and OS.is_process_running(local_server_pid):
		OS.kill(local_server_pid)

func leave(message: String) -> void:
	playing = false
	connected = false
	clear_match()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	room_code = ""
	local_room.clear()
	show_main(message)
