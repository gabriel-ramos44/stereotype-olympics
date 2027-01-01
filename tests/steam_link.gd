extends SceneTree
## Runs a real ENet connection through two links joined by an in-memory Steam.
const Link = preload("res://scripts/multiplayer/steam_link.gd")
const PORT := 27841

class Network:
	var lobbies := {}
	var inboxes := {}
	var random := RandomNumberGenerator.new()

class FakeSteam extends Object:
	signal lobby_created(result: int, id: int)
	signal lobby_match_list(lobbies: Array)
	signal lobby_joined(id: int, permissions: int, locked: bool, response: int)
	signal lobby_chat_update(id: int, member: int, by: int, state: int)
	signal network_messages_session_request(id: int)
	const LOBBY_TYPE_INVISIBLE := 3
	const LOBBY_DISTANCE_FILTER_WORLDWIDE := 3
	const LOBBY_COMPARISON_EQUAL := 0
	const CHAT_ROOM_ENTER_RESPONSE_SUCCESS := 1
	const CHAT_MEMBER_STATE_CHANGE_ENTERED := 1
	const NETWORKING_SEND_NO_NAGLE := 1
	const NETWORKING_SEND_AUTORESTART_BROKEN_SESSION := 32
	const RESULT_OK := 1
	var network: Network
	var id := 0
	var running := true
	var events: Array[Callable] = []
	var wanted := []

	func isSteamRunning() -> bool: return running
	func steamInitEx(_app: int, _embed: bool) -> Dictionary: return {"status": 0}
	func initRelayNetworkAccess() -> void: pass
	func getPersonaName() -> String: return "Player %d" % id
	func getSteamID() -> int: return id
	func run_callbacks() -> void:
		var due := events.duplicate()
		events.clear()
		for event in due:
			event.call()
	func createLobby(_type: int, _seats: int) -> void:
		network.lobbies[77] = {"data": {}, "members": [id]}
		events.append(func(): lobby_created.emit(RESULT_OK,77))
		events.append(func(): lobby_joined.emit(77,0,false,1))
	func setLobbyData(lobby: int, key: String, value: String) -> bool:
		network.lobbies[lobby].data[key] = value
		return true
	func getLobbyData(lobby: int, key: String) -> String: return network.lobbies[lobby].data.get(key,"")
	func addRequestLobbyListDistanceFilter(_distance: int) -> void: pass
	func addRequestLobbyListStringFilter(key: String, value: String, _comparison: int) -> void: wanted = [key,value]
	func requestLobbyList() -> void:
		var found := network.lobbies.keys().filter(func(lobby): return network.lobbies[lobby].data.get(wanted[0]) == wanted[1])
		events.append(func(): lobby_match_list.emit(found))
	func joinLobby(lobby: int) -> void:
		network.lobbies[lobby].members.append(id)
		events.append(func(): lobby_joined.emit(lobby,0,false,1))
	func leaveLobby(lobby: int) -> void: network.lobbies[lobby].members.erase(id)
	func getLobbyOwner(lobby: int) -> int: return network.lobbies[lobby].members[0]
	func getNumLobbyMembers(lobby: int) -> int: return network.lobbies[lobby].members.size()
	func getLobbyMemberByIndex(lobby: int, index: int) -> int: return network.lobbies[lobby].members[index]
	func acceptSessionWithUser(_id: int) -> bool: return true
	func sendMessageToUser(target: int, data: PackedByteArray, _flags: int, _channel: int) -> int:
		# Lose some datagrams, as the internet does.
		if network.random.randf() > 0.1:
			network.inboxes.get_or_add(target,[]).append({"identity": id, "payload": data})
		return RESULT_OK
	func receiveMessagesOnChannel(_channel: int, limit: int) -> Array:
		var inbox: Array = network.inboxes.get(id,[])
		var result := inbox.slice(0,limit)
		network.inboxes[id] = inbox.slice(limit)
		return result

func _initialize() -> void:
	call_deferred("run")

func link(network: Network, id: int) -> Link:
	var result := Link.new()
	result.steam = FakeSteam.new()
	result.steam.network = network
	result.steam.id = id
	root.add_child(result)
	return result

func until(condition: Callable) -> void:
	var limit := Time.get_ticks_msec()+15000
	while not condition.call():
		assert(Time.get_ticks_msec() < limit,"Timed out")
		await process_frame

func run() -> void:
	var network := Network.new()
	network.random.seed = 7
	var closed := link(network,9)
	closed.steam.running = false
	assert(not closed.open())
	closed.steam.running = true
	assert(closed.open(),"Steam opened later must be accepted")

	var host := link(network,1)
	assert(host.open())
	host.host("K7M4PX",PORT)
	await until(func(): return host.lobby == 77)
	assert(network.lobbies[77].data[Link.ROOM_KEY] == "K7M4PX")

	var missing := []
	closed.not_found.connect(func(): missing.append(true))
	closed.join("AAAAAA")
	await until(func(): return missing.size() == 1)

	var twin := link(network,1)
	assert(twin.open())
	var direct := []
	twin.joined.connect(func(port: int): direct.append(port))
	twin.join("K7M4PX")
	await until(func(): return direct == [PORT])
	assert(twin.lobby == 0 and network.lobbies[77].members == [1])

	var server := ENetMultiplayerPeer.new()
	assert(server.create_server(PORT,16) == OK)
	var arrived := []
	server.peer_connected.connect(func(id: int): arrived.append(id))
	var guests: Array[ENetMultiplayerPeer] = []
	var links: Array[Link] = []
	for id in [2,3]:
		var guest := link(network,id)
		assert(guest.open())
		var ports := []
		guest.joined.connect(func(port: int): ports.append(port))
		guest.join("K7M4PX")
		await until(func(): return ports.size() == 1)
		var peer := ENetMultiplayerPeer.new()
		assert(peer.create_client("127.0.0.1",ports[0]) == OK)
		guests.append(peer)
		links.append(guest)
	var poll := func():
		server.poll()
		for peer in guests:
			peer.poll()
	process_frame.connect(poll)
	await until(func(): return guests.all(func(peer): return peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED))
	await until(func(): return arrived.size() == 2)
	assert(host.sockets.size() == 2)

	# Reliable packets survive the losses, in order and to the right player.
	for i in 40:
		for peer in guests:
			server.set_target_peer(peer.get_unique_id())
			var large := PackedByteArray([i,peer.get_unique_id() & 255])
			large.resize(1100)
			assert(server.put_packet(large) == OK)
	for index in guests.size():
		var peer := guests[index]
		for i in 40:
			await until(func(): return peer.get_available_packet_count() > 0)
			var packet := peer.get_packet()
			assert(packet.size() == 1100 and packet[0] == i and packet[1] == peer.get_unique_id() & 255)
		peer.set_target_peer(1)
		peer.put_packet(PackedByteArray([index]))
	for i in guests.size():
		await until(func(): return server.get_available_packet_count() > 0)
		var sender := server.get_packet_peer()
		assert(guests[server.get_packet()[0]].get_unique_id() == sender)

	# Strangers cannot reach the room server.
	network.inboxes[1].append({"identity": 99, "payload": PackedByteArray([1])})
	await process_frame
	await process_frame
	assert(not host.sockets.has(99))

	# Someone who comes back gets a new path to the server.
	host.steam.lobby_chat_update.emit(77,3,3,2)
	assert(host.sockets.has(3))
	host.steam.lobby_chat_update.emit(77,3,3,1)
	assert(not host.sockets.has(3) and host.sockets.has(2))

	var lost := []
	links[0].host_left.connect(func(): lost.append(true))
	links[0].steam.lobby_chat_update.emit(77,3,3,2)
	assert(lost.is_empty())
	links[0].steam.lobby_chat_update.emit(77,1,1,2)
	assert(lost.size() == 1)

	process_frame.disconnect(poll)
	for peer in guests:
		peer.close()
	server.close()
	for item: Link in [closed,twin,host]+links:
		item.close()
		assert(item.sockets.is_empty() and item.lobby == 0)
		item.steam.free()
		item.free()
	print("TEST_RESULT: PASS")
	quit()
