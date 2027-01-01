extends Node
## Carries the room's ENet packets over Steam. The host keeps its local room server;
## each guest connects to a local port that ends at that server.
signal joined(port: int)
signal not_found
signal failed(message: String)
signal host_left

const APP_ID := 480 # Spacewar, Valve's public test application.
const ROOM_KEY := "stereotype_olympics_room"
const HOST_KEY := "host"
const PORT_KEY := "port"
const SEATS := 6
const CHANNEL := 0
const PATIENCE := 15.0

var steam: Object
var active := false
var lobby := 0
var host_id := 0
var server_port := 0
var room_code := ""
var searching := false
## One local socket for each remote player, by Steam ID.
var sockets := {}
var patience := Timer.new()

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	patience.one_shot = true
	patience.wait_time = PATIENCE
	patience.timeout.connect(give_up)
	add_child(patience)

## False when Steam is closed or the extension is missing. Safe to call again later.
func open() -> bool:
	if active:
		return true
	if not steam:
		if not Engine.has_singleton("Steam"):
			return false
		steam = Engine.get_singleton("Steam")
	if not steam.isSteamRunning() or steam.steamInitEx(APP_ID,false).status != 0:
		return false
	active = true
	steam.initRelayNetworkAccess()
	steam.lobby_created.connect(on_lobby_created)
	steam.lobby_match_list.connect(on_lobbies_found)
	steam.lobby_joined.connect(on_lobby_joined)
	steam.lobby_chat_update.connect(on_member_changed)
	steam.network_messages_session_request.connect(on_session_request)
	return true

func player_name() -> String:
	return steam.getPersonaName() if active else ""

func host(code: String, port: int) -> void:
	room_code = code
	server_port = port
	patience.start()
	steam.createLobby(steam.LOBBY_TYPE_INVISIBLE,SEATS)

func join(code: String) -> void:
	room_code = code
	searching = true
	patience.start()
	steam.addRequestLobbyListDistanceFilter(steam.LOBBY_DISTANCE_FILTER_WORLDWIDE)
	steam.addRequestLobbyListStringFilter(ROOM_KEY,code,steam.LOBBY_COMPARISON_EQUAL)
	steam.requestLobbyList()

func close() -> void:
	patience.stop()
	if active:
		pump() # Deliver the final disconnect packets.
	if lobby:
		steam.leaveLobby(lobby)
	lobby = 0
	host_id = 0
	server_port = 0
	room_code = ""
	searching = false
	for socket: PacketPeerUDP in sockets.values():
		socket.close()
	sockets.clear()

func hosting() -> bool:
	return server_port > 0

func give_up() -> void:
	failed.emit(tr("Steam did not respond."))

func on_lobby_created(result: int, id: int) -> void:
	if not hosting():
		if result == steam.RESULT_OK:
			steam.leaveLobby(id) # The room closed while Steam was still opening it.
		return
	patience.stop()
	if result != steam.RESULT_OK:
		failed.emit(tr("Steam could not open the room."))
		return
	lobby = id
	steam.setLobbyData(lobby,HOST_KEY,str(steam.getSteamID()))
	steam.setLobbyData(lobby,PORT_KEY,str(server_port))
	steam.setLobbyData(lobby,ROOM_KEY,room_code)

func on_lobbies_found(lobbies: Array) -> void:
	if not searching:
		return
	if lobbies.is_empty():
		searching = false
		patience.stop()
		not_found.emit()
		return
	if steam.getLobbyData(lobbies[0],HOST_KEY) == str(steam.getSteamID()):
		# A second copy of the game on this account reaches the local server directly.
		searching = false
		patience.stop()
		joined.emit(int(steam.getLobbyData(lobbies[0],PORT_KEY)))
		return
	steam.joinLobby(lobbies[0])

func on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	# The host also receives this for its own lobby.
	if hosting():
		return
	if not searching:
		steam.leaveLobby(id)
		return
	searching = false
	patience.stop()
	if response != steam.CHAT_ROOM_ENTER_RESPONSE_SUCCESS:
		not_found.emit()
		return
	lobby = id
	host_id = steam.getLobbyOwner(id)
	var socket := PacketPeerUDP.new()
	if socket.bind(0,"127.0.0.1") != OK:
		failed.emit(tr("Could not connect to server."))
		return
	sockets[host_id] = socket
	joined.emit(socket.get_local_port())

func on_member_changed(id: int, member: int, _by: int, state: int) -> void:
	# Someone is back: packets of the old connection must not reach the new one.
	if id == lobby and hosting() and state == steam.CHAT_MEMBER_STATE_CHANGE_ENTERED and sockets.has(member):
		sockets[member].close()
		sockets.erase(member)
	if id == lobby and member == host_id and state != steam.CHAT_MEMBER_STATE_CHANGE_ENTERED:
		host_left.emit()

func on_session_request(id: int) -> void:
	if id == host_id or hosting() and is_member(id):
		steam.acceptSessionWithUser(id)

func is_member(id: int) -> bool:
	for i in steam.getNumLobbyMembers(lobby):
		if steam.getLobbyMemberByIndex(lobby,i) == id:
			return true
	return false

func _process(_delta: float) -> void:
	if active:
		steam.run_callbacks()
		pump()

func pump() -> void:
	if not lobby:
		return
	while true:
		var messages: Array = steam.receiveMessagesOnChannel(CHANNEL,64)
		for message in messages:
			deliver(message.identity,message.payload)
		if messages.size() < 64:
			break
	# ENet already repeats what must arrive, so Steam only carries datagrams.
	var flags: int = steam.NETWORKING_SEND_NO_NAGLE | steam.NETWORKING_SEND_AUTORESTART_BROKEN_SESSION
	for id: int in sockets:
		var socket: PacketPeerUDP = sockets[id]
		while socket.get_available_packet_count() > 0:
			var packet := socket.get_packet()
			if not hosting():
				socket.set_dest_address("127.0.0.1",socket.get_packet_port())
			steam.sendMessageToUser(id,packet,flags,CHANNEL)

func deliver(id: int, packet: PackedByteArray) -> void:
	if not sockets.has(id):
		if not hosting() or not is_member(id):
			return
		var socket := PacketPeerUDP.new()
		if socket.connect_to_host("127.0.0.1",server_port) != OK:
			return
		sockets[id] = socket
	# A guest only answers after its own client has spoken.
	if hosting() or sockets[id].get_packet_port() > 0:
		sockets[id].put_packet(packet)
