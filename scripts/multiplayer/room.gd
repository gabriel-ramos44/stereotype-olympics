extends Node
## One private playtest room per server process. The room owner is always a client.
const Match = preload("res://scripts/multiplayer/network_match.gd")
const Link = preload("res://scripts/multiplayer/steam_link.gd")
const PORT := 27820
const VERSION := 8
const SPORTS = preload("res://scripts/ui/sports_theme.gd")
const Menu = preload("res://scripts/ui/festival_menu.gd")
const Sidebar = preload("res://scripts/ui/match_sidebar.gd")
const Settings = preload("res://scripts/settings.gd")
const Championship = preload("res://scripts/multiplayer/championship.gd")
const Points = preload("res://scripts/ui/match_points.gd")
const Ranking = preload("res://scripts/ui/championship_ranking.gd")
const Lobby = preload("res://scripts/ui/festival_lobby.gd")
const Briefing = preload("res://scripts/ui/match_briefing.gd")
const Catalog = preload("res://scripts/characters/character_catalog.gd")
const LobbyStage = preload("res://scripts/ui/festival_lobby_stage.gd")
const LOBBY_STAGE := "res://scenes/festival_lobby_stage.tscn"
var lobby_files: Array = []
const GAMES := ["Candid Commute", "Shit War", "Kangaroo - Outback", "Kangaroo - Circuit", "Street Crossing", "Knife Step"]
## Globe countries that can be drawn, with their maps. A championship visits each one once.
const EVENTS := {0: [0], 1: [1], 2: [2, 3], 3: [4], 4: [5]}
## Automatic sequence after a match, in seconds. The ranking opens in the lobby.
const LETTERING_TIME := 3.4
const POINTS_TIME := 5.5
const RANKING_TIME := 3.5
const CHAMPION_TIME := 6.0
const SEATS := 6
## Lowest and highest view by game.
const PITCH_LIMITS := {1: Vector2(-0.65, 0.6), 5: Vector2(-0.82, 1.1)}
## Size of the lobby cast. The server only draws an index, without loading the characters.
const LOOKS := 7
const SIDE := Vector2(30, 0)
## Seconds an interrupted room stays in the menu after the game is opened again.
const MEMORY_TIME := 3600.0
## Milliseconds, lowest and highest, before ENet gives up a connection. Loading can freeze a slow computer.
const PATIENCE := Vector2i(10000, 30000)
## Seconds of silence allowed once the map is ready. ENet alone could take twice its limit to notice.
const SILENCE_LIMIT := 10.0
var server := false
## Server: each member has "name", "seat", "look" and "ready". Clients keep a copy in local_room.
var peers := {}
## Recognizes this copy of the game when it connects again.
static var token := Crypto.new().generate_random_bytes(8).hex_encode()
## Server: the token of each connection.
var tokens := {}
## Server: [name, token] of whoever arrived during a match. They enter the lobby when it ends.
var waiting := {}
## Server: by token, the name, seat, look and points of whoever left during this championship.
var departed := {}
## Client: names by seat in the current match, and the seats that left it.
var roster := {}
var absent: Array[int] = []
## Seconds since each connection was last heard. Counted in physics steps, so a freeze of this copy does not add up.
var silence := {}
var alive_time := 0.0
## Client: the room to reconnect to, also kept on disk in case the game closes. Empty after leaving on purpose.
var last_room := {}
var memory_path := "" if DisplayServer.get_name() == "headless" else "user://last_room.dat"
var room_code := ""
var owner_id := 0
var generation := 0
var match_node: Node
var ready_peers := {}
## Server: members who read the instructions. The match waits for everyone, without a time limit.
var briefed := {}
## Server: when the countdown began, in the games without their own.
var counting_at := 0
var briefing: Briefing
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
var address: LineEdit
var nickname: LineEdit
var code: LineEdit
var status: Label
var overlay: CanvasLayer
var points: CanvasLayer
var local_menu_open := false
var suppress_mouse_until_release := true
var pending_create := false
var pending_name := ""
var pending_code := ""
var current_game := 0
var championship := Championship.new()
## Placed results of the match that just ended, kept until the lobby.
var results := []
var points_sent := false
var results_at := 0
var ranking := []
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
		if DisplayServer.get_name() != "headless":
			Settings.open()
		link = Link.new()
		add_child(link)
		link.joined.connect(open_client.bind("127.0.0.1"))
		link.not_found.connect(func(): quit_room(tr("Room code not found.")))
		link.failed.connect(leave)
		link.host_left.connect(func(): quit_room(tr("The host left the room.")))
		multiplayer.connected_to_server.connect(on_connected)
		multiplayer.connection_failed.connect(on_connection_failed)
		multiplayer.server_disconnected.connect(on_server_lost)
		recall_room()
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
		warm_lobby()
	var root := create_root()
	menu = Menu.new()
	root.add_child(menu)
	var default_endpoint := OS.get_environment("STEREOTYPE_SERVER") if OS.has_environment("STEREOTYPE_SERVER") else str(ProjectSettings.get_setting("network/room_server_address", "127.0.0.1"))
	var resumable := not last_room.is_empty()
	menu.setup(GAMES, pending_name, endpoint_saved if not endpoint_saved.is_empty() else default_endpoint, last_room.get("code", pending_code), resumable)
	menu.resume_requested.connect(reconnect)
	menu.room_requested.connect(connect_room)
	menu.practice_requested.connect(func(i: int):
		Briefing.pending = true
		get_tree().change_scene_to_file(Match.SCENES[i]))
	menu.form_opened.connect(prepare_form)
	menu.cancelled.connect(leave.bind(""))
	nickname = menu.nickname
	address = menu.address
	code = menu.code
	status = menu.status
	if not message.is_empty():
		menu.open_form(pending_create and not resumable, message, resumable)

## Reads the lobby and its cast before the menu appears, so entering a room does not freeze.
func warm_lobby() -> void:
	if not lobby_files.is_empty() or is_instance_valid(stage):
		return
	lobby_files = [LOBBY_STAGE]
	var looks: Dictionary = Catalog.data().variant_sets
	for look in LobbyStage.CAST:
		lobby_files.append(looks[look].base15)
	for path in lobby_files:
		ResourceLoader.load_threaded_request(path)

func take_lobby() -> Array:
	var files := lobby_files.map(func(path: String): return ResourceLoader.load_threaded_get(path))
	lobby_files.clear()
	return files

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

## Kept while in the room. The host's own local server would not survive, so it is not worth keeping.
func remember_room() -> void:
	if local_server_pid > 0:
		return
	last_room = {"code": room_code, "name": pending_name, "token": token, "address": endpoint_saved, "steam": link.active, "time": Time.get_unix_time_from_system()}
	if not memory_path.is_empty():
		var file := FileAccess.open(memory_path, FileAccess.WRITE)
		if file:
			file.store_var(last_room)

func recall_room() -> void:
	if memory_path.is_empty() or not FileAccess.file_exists(memory_path):
		return
	var file := FileAccess.open(memory_path, FileAccess.READ)
	var saved: Variant = file.get_var() if file else null
	if saved is Dictionary and saved.has_all(["code", "name", "token", "address", "steam", "time"]) and absf(Time.get_unix_time_from_system() - saved.time) < MEMORY_TIME:
		last_room = saved

func forget_room() -> void:
	last_room = {}
	if not memory_path.is_empty() and FileAccess.file_exists(memory_path):
		DirAccess.remove_absolute(memory_path)

func reconnect() -> void:
	nickname.text = last_room.name
	address.text = last_room.address
	code.text = last_room.code
	token = last_room.token
	menu.open_form(false, "", true)
	# Without Steam the form explains what is missing.
	if not last_room.steam or link.active:
		connect_room(false)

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

func set_patience(id: int) -> void:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var link_peer := peer.get_peer(id) if peer else null
	if link_peer:
		link_peer.set_timeout(32, PATIENCE.x, PATIENCE.y)

## Both sides say they are there every second, from the loaded map to the lobby.
@rpc("any_peer", "call_remote", "unreliable")
func alive() -> void:
	silence[multiplayer.get_remote_sender_id()] = 0.0

func check_silence(delta: float) -> void:
	var others := []
	if server:
		if playing or loading:
			others = ready_peers.keys()
	elif playing or (is_briefing() and not briefing.loading):
		others = [1]
	if others.is_empty():
		silence.clear()
		return
	alive_time += delta
	var speak := alive_time >= 1.0
	if speak:
		alive_time = 0.0
	for id in others:
		if speak:
			alive.rpc_id(id)
		silence[id] = silence.get(id, 0.0) + delta
		if silence[id] < SILENCE_LIMIT:
			continue
		silence.erase(id)
		if not server:
			on_server_lost()
			return
		on_peer_left(id)
		multiplayer.multiplayer_peer.disconnect_peer(id)

func on_connected() -> void:
	set_patience(1)
	request_room.rpc_id(1, VERSION, pending_create, pending_name, pending_code, token)

func on_connection_failed() -> void:
	leave(tr("Could not connect to server."))

func on_server_lost() -> void:
	leave(tr("Connection to server lost."))

@rpc("any_peer", "call_remote", "reliable")
func request_room(version: int, create: bool, player_name: String, supplied_code: String, supplied_token := "") -> void:
	if not server:
		return
	var id := multiplayer.get_remote_sender_id()
	if tokens.has(id):
		return
	player_name = player_name.strip_escapes().strip_edges().left(24)
	if version != VERSION or player_name.is_empty():
		reject.rpc_id(id, tr("Incompatible game version or invalid name."))
		return
	# The same copy is back before its old connection timed out.
	var old: Variant = tokens.find_key(supplied_token)
	if old != null:
		on_peer_left(old)
		multiplayer.multiplayer_peer.disconnect_peer(old)
	if create:
		if not room_code.is_empty():
			reject.rpc_id(id, tr("A room is already open on this test server."))
			return
		room_code = generate_code()
		owner_id = id
	elif supplied_code != room_code or room_code.is_empty():
		reject.rpc_id(id, tr("Room code not found."), true)
		return
	if peers.size() + waiting.size() >= SEATS:
		reject.rpc_id(id, tr("Room is full."))
		return
	tokens[id] = supplied_token
	set_patience(id)
	if playing or loading:
		waiting[id] = [player_name, supplied_token]
		wait_for_match.rpc_id(id)
		return
	admit(id, player_name, supplied_token)
	broadcast_room()

## Whoever comes back keeps the points and, when still free, the seat and the look.
func admit(id: int, player_name: String, supplied_token: String) -> void:
	var key := supplied_token
	if not departed.has(key):
		# The game was opened again, so only the name is left to compare.
		for other in departed:
			if departed[other].name == player_name:
				key = other
	var past: Dictionary = departed.get(key, {})
	departed.erase(key)
	var seats := free_value("seat", SEATS)
	var looks := free_value("look", LOOKS)
	peers[id] = {
		"name": player_name,
		"seat": past.seat if past.get("seat") in seats else seats[0],
		"look": past.look if past.get("look") in looks else looks.pick_random(),
		"ready": false
	}
	if past.has("record"):
		championship.restore(id, past.record)
	print("ROOM_MEMBER_COUNT: ", peers.size())

@rpc("authority", "call_remote", "reliable")
func wait_for_match() -> void:
	menu.wait_turn(tr("A match is in progress. You will join when it ends."))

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
func reject(message: String, gone := false) -> void:
	if gone:
		forget_room()
	leave(message)

## Newcomers did not play the match, so they go straight to the lobby.
func broadcast_room(standings := [], newcomers := []) -> void:
	for id in peers:
		room_updated.rpc_id(id, room_code, owner_id, peers, [] if id in newcomers else standings)

## The server only sends this while the room is in the lobby. The ranking follows a scored match.
@rpc("authority", "call_remote", "reliable")
func room_updated(value: String, host: int, members: Dictionary, standings := []) -> void:
	if not standings.is_empty():
		ranking = standings
	room_code = value
	owner_id = host
	local_room = members
	remember_room()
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
		var warm := take_lobby()
		stage = load(LOBBY_STAGE).instantiate()
		stage.visible = not from_menu
		add_child(stage)
		warm.clear()
	var root := create_root()
	lobby = Lobby.new()
	root.add_child(lobby)
	lobby.hide()
	lobby.start_requested.connect(func(): request_start.rpc_id(1))
	lobby.ready_requested.connect(func(value: bool): mark_ready.rpc_id(1, value))
	lobby.leave_requested.connect(quit_room)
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
			if not ranking.is_empty():
				stage.step_aside(1.0)
			await stage.arrive(-stage.LOOK_UP).finished
		if current != view:
			return
	if not ranking.is_empty():
		var panel := Ranking.new()
		root.add_child(panel)
		panel.present(ranking[0], ranking[1], ranking[2])
		await get_tree().create_timer(panel.TOTAL_TIME + (CHAMPION_TIME if panel.final else RANKING_TIME)).timeout
		if current != view:
			return
		ranking = []
		var closing := panel.dismiss()
		if is_instance_valid(stage):
			closing = stage.step_back()
		await closing.finished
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
		championship.clear()
		departed.clear()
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
	briefed.clear()
	counting_at = 0
	results = []
	points_sent = false
	# The lobby seat, and its colour, follows the player. Places come in pairs.
	var seats := {}
	var names := {}
	for id in peers:
		seats[id] = peers[id].seat
		names[seats[id]] = peers[id].name
	var count := ceili((seats.values().max() + 1) / 2.0) * 2
	# Looks in the subway and the knives, starting lanes for the kangaroos.
	var appearance_seed := randi_range(1, 2147483647)
	var draw := [current_event, randi() % 100000, played]
	for id in peers:
		load_match.rpc_id(id, generation, game, count, seats.values(), seats[id], appearance_seed, names, draw)
	match_node = Match.new()
	add_child(match_node)
	match_node.set_meta("seats", seats)
	match_node.setup(game, count, seats.values(), 0, true, appearance_seed)
	match_node.presentation_event.connect(broadcast_presentation)
	match_node.process_mode = Node.PROCESS_MODE_DISABLED

@rpc("authority", "call_remote", "reliable")
func load_match(epoch: int, game: int, count: int, seats: Array, slot: int, appearance_seed: int, names: Dictionary, draw: Array) -> void:
	generation = epoch
	current_game = game
	loaded_slot = slot
	roster = names
	absent.clear()
	view += 1
	var current := view
	ranking = []
	var sweep := is_instance_valid(stage)
	if is_instance_valid(ui):
		ui.hide()
	if sweep:
		var before: Array[int] = []
		before.assign(draw[2])
		# The scene loads while the globe spins. Building it freezes the picture, so that waits for the instructions.
		ResourceLoader.load_threaded_request(Match.SCENES[game])
		stage.draw_event(draw[0], draw[1], before)
		await stage.event_drawn
		if current != view:
			return
	open_briefing(names, sweep)
	if sweep:
		await briefing.covered
		if current != view:
			return
	discard(stage)
	stage = null
	discard(stadium)
	stadium = null
	var scene: PackedScene
	if sweep:
		await briefing.settled
		while current == view and ResourceLoader.load_threaded_get_status(Match.SCENES[game]) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		if current != view:
			return
		scene = ResourceLoader.load_threaded_get(Match.SCENES[game])
	match_node = Match.new()
	add_child(match_node)
	match_node.setup(game, count, seats, slot, false, appearance_seed)
	for seat in absent:
		match_node.vacate(seat)
	if game == 0:
		match_node.arena.hud.route.set_names(names)
	else:
		match_node.arena.names = names
	match_node.arena.hud.result.set_actions([]) # The room moves on by itself.
	match_node.process_mode = Node.PROCESS_MODE_DISABLED
	if game == 0:
		match_node.arena.hud.clear_countdown() # It appears when the match begins.
	# The first frames of the map are slow. Ready appears after them.
	for frame in 2:
		await get_tree().process_frame
		if current != view:
			return
	briefing.set_loading(false)
	match_loaded.rpc_id(1, epoch)

func open_briefing(names: Dictionary, sweep: bool) -> void:
	close_briefing()
	var layer := CanvasLayer.new()
	layer.layer = Briefing.LAYER
	add_child(layer)
	briefing = Briefing.new()
	briefing.online = true
	layer.add_child(briefing)
	briefing.open(current_game, sweep)
	briefing.set_loading(true)
	briefing.set_players(names, [], loaded_slot)
	briefing.ready_changed.connect(func(value: bool): mark_briefed.rpc_id(1, generation, value))
	briefing.set_meta("names", names)

func close_briefing() -> void:
	if is_instance_valid(briefing):
		var layer := briefing.get_parent()
		remove_child(layer)
		layer.queue_free()
	briefing = null

func is_briefing() -> bool:
	return is_instance_valid(briefing) and briefing.is_open()

@rpc("any_peer", "call_remote", "reliable")
func match_loaded(epoch: int) -> void:
	if not server or not loading or epoch != generation or not peers.has(multiplayer.get_remote_sender_id()):
		return
	ready_peers[multiplayer.get_remote_sender_id()] = true
	print("ROOM_LOADED: ", ready_peers.size(), "/", peers.size())
	send_briefed()
	try_begin()

@rpc("any_peer", "call_remote", "reliable")
func mark_briefed(epoch: int, value: bool) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not server or not loading or counting_at > 0 or epoch != generation or not ready_peers.has(id):
		return
	if value:
		briefed[id] = true
	else:
		briefed.erase(id)
	send_briefed()
	try_begin()

func send_briefed() -> void:
	var seats := briefed.keys().map(func(id: int): return peers[id].seat)
	for id in ready_peers:
		show_briefed.rpc_id(id, generation, seats)

@rpc("authority", "call_remote", "reliable")
func show_briefed(epoch: int, seats: Array) -> void:
	if epoch == generation and is_instance_valid(briefing):
		briefing.set_players(briefing.get_meta("names"), seats, loaded_slot)

func try_begin() -> void:
	if counting_at > 0 or ready_peers.size() < peers.size() or briefed.size() < peers.size():
		return
	if current_game not in Briefing.COUNTED:
		begin()
		return
	counting_at = Time.get_ticks_msec()
	for id in peers:
		count_down.rpc_id(id, generation)

@rpc("authority", "call_remote", "reliable")
func count_down(epoch: int) -> void:
	if epoch == generation and is_instance_valid(briefing):
		briefing.close()
		briefing.countdown.begin()
		show_game_menu(false)

func begin() -> void:
	loading = false
	playing = true
	counting_at = 0
	played.append(current_event)
	match_node.process_mode = Node.PROCESS_MODE_INHERIT
	for id in peers:
		begin_match.rpc_id(id, generation)
@rpc("authority", "call_remote", "reliable")
func begin_match(epoch: int) -> void:
	if epoch != generation or not is_instance_valid(match_node):
		return
	playing = true
	if is_briefing():
		briefing.close()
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
	check_silence(delta)
	if server and counting_at > 0 and Time.get_ticks_msec() - counting_at >= Briefing.Countdown.SECONDS * 1000:
		begin()
	elif server and loading and ready_peers.size() < peers.size() and Time.get_ticks_msec() - loading_at > 60000:
		return_to_lobby()
	if not playing or not is_instance_valid(match_node):
		return
	elapsed += delta
	if server:
		if elapsed >= 0.05:
			elapsed = 0.0
			send_state()
		if match_node.arena.finished:
			advance_results()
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
	if server or not is_instance_valid(match_node) or not (playing or is_briefing()):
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
		var turn: Vector2 = event.relative * 0.003 * Settings.mouse_speed
		match_node.local_yaw = wrapf(match_node.local_yaw - turn.x, -PI, PI)
		var limits: Vector2 = PITCH_LIMITS.get(current_game, Vector2(-1.2, 1.0))
		match_node.local_pitch = clampf(match_node.local_pitch - turn.y, limits.x, limits.y)

## Server: lettering, points and back to the lobby with the ranking.
func advance_results() -> void:
	if results.is_empty():
		results = Championship.placed(match_node.arena.match_report())
		var owners := {}
		var seats: Dictionary = match_node.get_meta("seats")
		for id in seats:
			owners[seats[id]] = id
		championship.add(results, owners)
		results_at = Time.get_ticks_msec()
	var waited := (Time.get_ticks_msec() - results_at) / 1000.0
	if waited >= LETTERING_TIME + POINTS_TIME:
		return_to_lobby()
	elif waited >= LETTERING_TIME and not points_sent:
		points_sent = true
		var rows := results.map(func(entry: Dictionary): return [entry.slot, entry.place, entry.points, entry.value])
		for id in peers:
			show_points.rpc_id(id, generation, rows)

@rpc("authority", "call_remote", "reliable")
func show_points(epoch: int, rows: Array) -> void:
	if epoch != generation or not is_instance_valid(match_node):
		return
	var names := {}
	for member in local_room.values():
		names[member.seat] = member.name
	match_node.arena.hud.result.dismiss()
	points = CanvasLayer.new()
	points.layer = 25
	add_child(points)
	var board := Points.new()
	points.add_child(board)
	board.present(rows.map(func(row: Array): return {"seat": row[0], "name": names.get(row[0], ""), "place": row[1], "points": row[2], "detail": describe(row[3])}), loaded_slot)

## Races have a time and the other games a score.
func describe(value: float) -> String:
	if current_game not in [2, 3, 4]:
		return tr("Score %d") % value
	return tr("%d:%02d") % [int(value) / 60, int(value) % 60] if value >= 0.0 else tr("DNF")
func return_everyone() -> void:
	request_lobby.rpc_id(1, generation)

func show_game_menu(open: bool) -> void:
	local_menu_open = open
	if current_game == 4 and is_instance_valid(match_node):
		match_node.arena.menu_open = open
	if not open:
		suppress_mouse_until_release = true
	if is_instance_valid(overlay):
		overlay.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open or is_briefing() or current_game in [0, 4] or match_node.finished else Input.MOUSE_MODE_CAPTURED
	if is_briefing():
		briefing.side.visible = not open # Both panels use the same side.
	if not open:
		if is_briefing():
			briefing.focus()
		return
	overlay = CanvasLayer.new()
	overlay.layer = 30
	add_child(overlay)
	var actions := [[tr("Resume"), show_game_menu.bind(false)], [tr("Leave Room"), quit_room]]
	if multiplayer.get_unique_id() == owner_id:
		actions.insert(1, [tr("Return to Lobby"), return_everyone])
	var sidebar := Sidebar.new()
	overlay.add_child(sidebar)
	sidebar.setup(tr("Online Room"), actions, "", false)
	sidebar.open()

@rpc("any_peer", "call_remote", "reliable")
func request_lobby(epoch: int) -> void:
	if server and multiplayer.get_remote_sender_id() == owner_id and epoch == generation:
		return_to_lobby()

func return_to_lobby() -> void:
	# An interrupted match gives no points, so its country can be drawn again.
	if results.is_empty() and playing:
		played.erase(current_event)
	playing = false
	loading = false
	counting_at = 0
	clear_match()
	for member in peers.values():
		member.ready = false
	var newcomers := waiting.keys()
	for id in newcomers:
		admit(id, waiting[id][0], waiting[id][1])
	waiting.clear()
	if not peers.has(owner_id):
		owner_id = peers.keys()[0]
	broadcast_room(standings() if not results.is_empty() else [], newcomers)
	results = []

## Ranking rows, matches played and matches in the championship.
func standings() -> Array:
	var rows := championship.ranking().filter(func(entry: Dictionary): return peers.has(entry.slot)).map(func(entry: Dictionary):
		var member: Dictionary = peers[entry.slot]
		return {"place": entry.place, "name": member.name, "seat": member.seat, "gained": entry.gained, "total": entry.value})
	return [rows, played.size(), EVENTS.size()]

func clear_match() -> void:
	close_briefing()
	if is_instance_valid(match_node):
		remove_child(match_node)
		match_node.queue_free()
		match_node = null
	if is_instance_valid(overlay):
		overlay.queue_free()
		overlay = null
	if is_instance_valid(points):
		points.queue_free()
		points = null

func on_peer_left(id: int) -> void:
	waiting.erase(id)
	var left_token: String = tokens.get(id, "")
	tokens.erase(id)
	var member: Dictionary = peers.get(id, {})
	if not member.is_empty():
		departed[left_token] = {"name": member.name, "seat": member.seat, "look": member.look}
		if championship.records.has(id):
			departed[left_token].record = championship.records[id]
	peers.erase(id)
	championship.records.erase(id)
	ready_peers.erase(id)
	briefed.erase(id)
	if peers.is_empty() and waiting.is_empty():
		playing = false
		loading = false
		counting_at = 0
		clear_match()
		room_code = ""
		owner_id = 0
		played.clear()
		departed.clear()
		results = []
		return
	if member.is_empty():
		return
	if id == owner_id and not peers.is_empty():
		owner_id = peers.keys()[0]
	if not playing and not loading:
		broadcast_room()
	elif results.is_empty():
		if peers.size() < 2:
			return_to_lobby()
			return
		for other in peers:
			player_left.rpc_id(other, generation, member.seat, owner_id)
		match_node.vacate(member.seat)
		if loading and counting_at == 0:
			send_briefed()
			try_begin()

## The match goes on without that player, even if this copy is still loading it.
@rpc("authority", "call_remote", "reliable")
func player_left(epoch: int, seat: int, host: int) -> void:
	if epoch != generation:
		return
	owner_id = host
	absent.append(seat)
	roster.erase(seat)
	if is_instance_valid(match_node):
		match_node.vacate(seat)

func stop_local_server() -> void:
	if local_server_pid > 0 and OS.is_process_running(local_server_pid):
		OS.kill(local_server_pid)
	local_server_pid = -1

func _exit_tree() -> void:
	take_lobby() # A practice match does not need them in memory.
	if link:
		link.close()
	stop_local_server()

## On purpose, or because the room is gone. There is nothing to reconnect to.
func quit_room(message := "") -> void:
	forget_room()
	leave(message)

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
	ranking = []
	show_main(message)
