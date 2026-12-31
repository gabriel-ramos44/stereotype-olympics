extends Node
## One private playtest room per server process. The room owner is always a client.
const Match = preload("res://scripts/multiplayer/network_match.gd")
const Link = preload("res://scripts/multiplayer/steam_link.gd")
const PORT := 27820
const VERSION := 2
const SPORTS = preload("res://scripts/ui/sports_theme.gd")
const Menu = preload("res://scripts/ui/festival_menu.gd")
const Lobby = preload("res://scripts/ui/festival_lobby.gd")
const GAMES := ["Candid Commute", "India", "Kangaroo - Outback", "Kangaroo - Circuit", "Street Crossing"]
## Globe countries that can be drawn, with their maps. The United Kingdom waits for the online knives.
const EVENTS := {0: [0], 1: [1], 2: [2, 3], 3: [4]}
const SEATS := 6
## Size of the lobby cast. The server only draws an index, without loading the characters.
const LOOKS := 7
const SIDE := Vector2(30, 0)
var server := false
## Server: each member has "name", "seat", "look" and "ready". Clients keep a copy in local_room.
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
var played: Array[int] = []
var current_event := -1
var cycle := randi() % 2
var ui: CanvasLayer
var menu: Menu
var lobby: Lobby
var lobby_state := []
var stadium: Node3D
var stage: Node3D
## Changes with every screen, so an interrupted camera move does not open an old one.
var view := 0
var panel: VBoxContainer
var address: LineEdit
var nickname: LineEdit
var code: LineEdit
var status: Label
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
var link: Link
var use_steam := DisplayServer.get_name() != "headless"
var steam_port := 0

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
		link = Link.new()
		add_child(link)
		link.joined.connect(open_client.bind("127.0.0.1"))
		link.not_found.connect(func(): leave(tr("Room code not found.")))
		link.failed.connect(leave)
		link.host_left.connect(func(): leave(tr("The host left the room.")))
		multiplayer.connected_to_server.connect(on_connected)
		multiplayer.connection_failed.connect(on_connection_failed)
		multiplayer.server_disconnected.connect(on_server_lost)
		show_main()

func create_root() -> Control:
	if is_instance_valid(ui):
		ui.queue_free()
	ui = CanvasLayer.new()
	ui.layer = 20
	add_child(ui)
	var root := Control.new()
	ui.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = SPORTS.festival_theme()
	style_fields(root.theme)
	return root

func swap(from: Node3D, to: Node3D) -> void:
	from.hide()
	from.process_mode = Node.PROCESS_MODE_DISABLED
	to.show()
	to.process_mode = Node.PROCESS_MODE_INHERIT

func discard(venue: Node3D) -> void:
	if is_instance_valid(venue):
		remove_child(venue)
		venue.queue_free()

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
	view += 1
	var current := view
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if DisplayServer.get_name() != "headless":
		if is_instance_valid(ui):
			ui.hide()
		if not is_instance_valid(stadium):
			stadium = preload("res://scenes/festival_stadium.tscn").instantiate()
			stadium.visible = not is_instance_valid(stage)
			add_child(stadium)
		if is_instance_valid(stage):
			if stage.visible:
				await stage.leave(-SIDE).finished
				if current != view:
					return
			swap(stage, stadium)
			discard(stage)
			stage = null
			await stadium.arrive(-SIDE).finished
			if current != view:
				return
	var root := create_root()
	menu = Menu.new()
	root.add_child(menu)
	var default_endpoint := OS.get_environment("STEREOTYPE_SERVER") if OS.has_environment("STEREOTYPE_SERVER") else str(ProjectSettings.get_setting("network/room_server_address", "127.0.0.1"))
	menu.setup(GAMES, pending_name, endpoint_saved if not endpoint_saved.is_empty() else default_endpoint, pending_code)
	menu.room_requested.connect(connect_room)
	menu.practice_requested.connect(func(i: int): get_tree().change_scene_to_file(Match.SCENES[i]))
	menu.form_opened.connect(prepare_form)
	nickname = menu.nickname
	address = menu.address
	code = menu.code
	status = menu.status
	if not message.is_empty():
		menu.open_form(pending_create, message)

func is_local(endpoint: String) -> bool:
	return endpoint.get_slice(":", 0) in ["127.0.0.1", "localhost"]

## Steam replaces the server address. A dedicated server configured for the build keeps its field.
func prepare_form() -> void:
	if not use_steam or not is_local(address.text.strip_edges()):
		return
	if link.open():
		menu.hide_server()
		if nickname.text.is_empty():
			nickname.text = link.player_name().left(nickname.max_length)
	else:
		menu.hint = tr("Open Steam to play with friends online.")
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
	var over_steam: bool = use_steam and link.active and is_local(endpoint)
	steam_port = port if over_steam and create else 0
	if over_steam and not create:
		link.join(pending_code)
		return
	if auto_host_local and create and is_local(endpoint) and (local_server_pid <= 0 or not OS.is_process_running(local_server_pid)):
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
			await get_tree().create_timer(1.5).timeout
	open_client(port, endpoint)

func open_client(port: int, endpoint: String) -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(endpoint, port) != OK:
		leave(tr("Could not connect to server."))
		return
	multiplayer.multiplayer_peer = peer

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
	player_name = player_name.strip_escapes().strip_edges().left(24)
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
	if playing or loading or peers.size() >= SEATS:
		reject.rpc_id(id, tr("Room is full or a game is in progress."))
		return
	peers[id] = {"name": player_name, "seat": free_value("seat", SEATS)[0], "look": free_value("look", LOOKS).pick_random(), "ready": false}
	print("ROOM_MEMBER_COUNT: ", peers.size())
	broadcast_room()

func free_value(field: String, count: int) -> Array:
	var taken := peers.values().map(func(member: Dictionary): return member[field])
	return range(count).filter(func(value: int): return value not in taken)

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
		room_updated.rpc_id(id, room_code, owner_id, peers)

## The server only sends this while the room is in the lobby.
@rpc("authority", "call_remote", "reliable")
func room_updated(value: String, host: int, members: Dictionary) -> void:
	room_code = value
	owner_id = host
	local_room = members
	playing = false
	clear_match()
	if steam_port > 0 and not link.hosting():
		link.host(room_code, steam_port)
	show_lobby()

func show_lobby() -> void:
	# A draw hides the lobby. Anything else only needs the new state.
	if is_instance_valid(lobby) and ui.visible:
		refresh_lobby()
		return
	view += 1
	var current := view
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var from_menu := is_instance_valid(stadium) and stadium.visible
	if not is_instance_valid(stage) and DisplayServer.get_name() != "headless":
		stage = load("res://scenes/festival_lobby_stage.tscn").instantiate()
		stage.visible = not from_menu
		add_child(stage)
	var root := create_root()
	lobby = Lobby.new()
	root.add_child(lobby)
	lobby.hide()
	lobby.start_requested.connect(func(): request_start.rpc_id(1))
	lobby.ready_requested.connect(func(value: bool): mark_ready.rpc_id(1, value))
	lobby.leave_requested.connect(leave.bind(""))
	lobby_state.clear()
	refresh_lobby()
	if is_instance_valid(stage):
		if from_menu:
			await stadium.leave(SIDE).finished
			if current != view:
				return
			swap(stadium, stage)
			await stage.arrive(SIDE).finished
		else:
			stage.show_track()
			await stage.arrive(-stage.LOOK_UP).finished
		if current != view:
			return
	lobby.show()
	lobby.focus_first()

func refresh_lobby() -> void:
	if is_instance_valid(stage):
		var players: Array[Dictionary] = []
		players.resize(SEATS)
		for id in local_room:
			var member: Dictionary = local_room[id]
			players[member.seat] = {"name": member.name, "look": stage.CAST[member.look], "host": id == owner_id, "ready": member.ready}
		stage.set_players(players)
	var own := multiplayer.get_unique_id()
	var state := [room_code, own == owner_id, local_room[own].ready, can_start(local_room)]
	if state != lobby_state:
		lobby_state = state
		lobby.setup(state[0], state[1], state[2], state[3])

func can_start(members: Dictionary) -> bool:
	return members.size() > 1 and members.values().all(func(member: Dictionary): return member.ready)

@rpc("any_peer", "call_remote", "reliable")
func mark_ready(value: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if server and peers.has(id) and not playing and not loading:
		peers[id].ready = value
		broadcast_room()

@rpc("any_peer", "call_remote", "reliable")
func request_start() -> void:
	if not server or multiplayer.get_remote_sender_id() != owner_id or playing or loading or not can_start(peers):
		return
	var left := EVENTS.keys().filter(func(event: int): return event not in played)
	if left.is_empty():
		left = EVENTS.keys().filter(func(event: int): return event != played[-1])
		played.clear()
		cycle += 1
	current_event = left.pick_random()
	var maps: Array = EVENTS[current_event]
	start_game(maps[cycle % maps.size()])

func start_game(game: int) -> void:
	current_game = game
	print("ROOM_LOADING: ", game)
	generation += 1
	loading = true
	loading_at = Time.get_ticks_msec()
	ready_peers.clear()
	var order := peers.keys()
	order.sort_custom(func(a: int, b: int): return peers[a].seat < peers[b].seat)
	var seats := {}
	var seat_names := {}
	# Only India has teams. Elsewhere the lobby seat, and its colour, follows the player.
	current_size = ceili(order.size() / 2.0) if game == 1 else int(peers[order[-1]].seat) / 2 + 1
	for i in order.size():
		var id: int = order[i]
		seats[id] = i / 2 + (i % 2) * current_size if game == 1 else int(peers[id].seat)
		if game == 0:
			seat_names[seats[id]] = peers[id].name
	fill_bots = game == 1 # A bot completes the smaller team.
	var appearance_seed := randi_range(1, 2147483647) if game == 0 else 0
	var draw := [current_event, randi() % 100000, played]
	for id in peers:
		load_match.rpc_id(id, generation, game, current_size, seats.values(), seats[id], fill_bots, appearance_seed, seat_names, draw)
	match_node = Match.new()
	add_child(match_node)
	match_node.set_meta("seats", seats)
	match_node.setup(game, current_size, seats.values(), 0, true, fill_bots, appearance_seed)
	match_node.presentation_event.connect(broadcast_presentation)
	match_node.process_mode = Node.PROCESS_MODE_DISABLED

@rpc("authority", "call_remote", "reliable")
func load_match(epoch: int, game: int, size: int, seats: Array, slot: int, bots: bool, appearance_seed: int, seat_names: Dictionary, draw: Array) -> void:
	generation = epoch
	current_game = game
	current_size = size
	loaded_slot = slot
	view += 1
	var current := view
	if is_instance_valid(ui):
		ui.hide()
	if is_instance_valid(stage):
		var before: Array[int] = []
		before.assign(draw[2])
		stage.draw_event(draw[0], draw[1], before)
		await stage.event_drawn
		if current != view:
			return
	discard(stage)
	stage = null
	discard(stadium)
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
		played.append(current_event)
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
	for member in peers.values():
		member.ready = false
	broadcast_room()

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
		played.clear()
		return
	if id == owner_id:
		owner_id = peers.keys()[0]
	if playing or loading:
		return_to_lobby()
	else:
		broadcast_room()

func stop_local_server() -> void:
	if local_server_pid > 0 and OS.is_process_running(local_server_pid):
		OS.kill(local_server_pid)
	local_server_pid = -1

func _exit_tree() -> void:
	if link:
		link.close()
	stop_local_server()

func leave(message: String) -> void:
	playing = false
	connected = false
	clear_match()
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	# Steam guests reach the room through this copy of the game, so it ends here.
	if link.hosting():
		stop_local_server()
	link.close()
	steam_port = 0
	room_code = ""
	local_room.clear()
	show_main(message)
