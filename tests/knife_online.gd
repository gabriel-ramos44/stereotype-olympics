extends SceneTree
## A server and a client of the knives in one process, joined by serialized messages.
const Sync = preload("res://scripts/multiplayer/knife_sync.gd")
const Championship = preload("res://scripts/multiplayer/championship.gd")
const STEP := 1.0 / 60
const SEATS := [0, 3, 5]
var server: Node3D
var client: Node3D
var host := Sync.new()
var guest := Sync.new()
var controls := {}
var events := []
var heard := []
var yaw := 0.0
var pitch := 0.0
var ticks := 0

func _initialize() -> void:
	call_deferred("run")

func open(slot: int) -> Node3D:
	var arena: Node3D = load("res://scenes/knife_step.tscn").instantiate()
	arena.set_meta("online", true)
	arena.set_meta("local_slot", slot)
	arena.participant_count = 6
	arena.appearance_seed = 9571
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(320, 180)
	root.add_child(viewport)
	viewport.add_child(arena)
	arena.set_physics_process(false)
	return arena

func wire(value: Variant) -> Variant:
	return bytes_to_var(var_to_bytes(value))

func press(slot: int, buttons: int, move := Vector2.ZERO) -> void:
	controls[slot].edges = buttons
	controls[slot].held = buttons
	controls[slot].move = move

func tick(count: int) -> void:
	for i in count:
		for slot in controls:
			host.apply_input(slot, controls[slot], STEP)
			controls[slot].edges = 0
		server._physics_process(STEP)
		ticks += 1
		for event in events:
			heard.append(event[0])
			guest.apply_event(event[0], wire(event[1]))
		events.clear()
		if ticks % 3 == 0:
			sync(false)
		guest.process(STEP, yaw, pitch)
		await physics_frame

func sync(first: bool) -> void:
	guest.apply_snapshot(wire(host.snapshot()), first)
	client.apply_match_state(wire(server.match_state()))

func places(arena: Node3D) -> Array:
	return Championship.placed(arena.match_report()).map(func(entry: Dictionary): return [entry.slot, entry.place, entry.value, entry.points])

## Stands the guest in front of a rival, at the given distance.
func face(slot: int, distance: float) -> void:
	server.actors[slot].restart(Vector3.ZERO, PI)
	server.actors[3].restart(Vector3(0, 0, distance), 0)
	controls[slot].yaw = PI
	controls[3].yaw = 0.0
	press(slot, 0)
	press(3, 0)
	yaw = 0.0
	await tick(12)

func run() -> void:
	server = open(0)
	client = open(3)
	host.presentation_event.connect(func(kind: String, data: Array): events.append([kind, data]))
	host.setup(server, true, SEATS, 0)
	guest.setup(client, false, SEATS, 3)
	await physics_frame
	assert(client.player == client.actors[3] and client.player.camera.current and server.bots.is_empty() and client.bots.is_empty())
	for index in 6:
		assert(server.actors[index].appearance == client.actors[index].appearance)
		for arena in [server, client]:
			assert(arena.actors[index].visible == (index in SEATS) and arena.actors[index].has_meta("vacant") != (index in SEATS))
	assert(server.match_report().size() == 3 and client.match_hud.count == "3/3")
	var view := guest.start_view()
	yaw = view.x
	assert(is_equal_approx(yaw, server.actors[3].rotation.y) and view.y == 0.0)
	for slot in SEATS:
		controls[slot] = {"move": Vector2.ZERO, "yaw": server.actors[slot].rotation.y, "pitch": 0.0, "held": 0, "edges": 0, "released": 0}
		for other in SEATS:
			assert(other == slot or server.actors[slot].position.distance_to(server.actors[other].position) >= 12.0)
	sync(true)
	# Movement goes through the server and the copy follows it.
	var start: Vector3 = client.player.position
	press(3, 0, Vector2(0, -1))
	await tick(40)
	press(3, 0)
	await tick(20)
	assert(server.actors[3].position.distance_to(start) > 2.5)
	assert(client.player.position.distance_to(server.actors[3].position) < 0.05)
	# The local view turns at once, before any answer.
	guest.process(STEP, yaw + 0.4, 2.0)
	assert(absf(angle_difference(client.player.rotation.y, yaw + 0.4)) < 0.001)
	assert(is_equal_approx(client.player.camera.rotation.x, client.player.PITCH_MAX))
	press(3, 1)
	await tick(12)
	assert(client.player.position.y > 0.5 and client.player.character.current_clip.begins_with("Jump"))
	await tick(50)
	press(3, 2, Vector2(1, 0))
	await tick(3)
	assert(client.match_hud.charge < 0.2 and "step" in heard)
	await tick(70)
	assert(client.match_hud.charge == 1.0)
	# A client that only believes it attacked takes no life.
	await face(0, 0.95)
	client.actors[3].begin_cut(false, 0, 0)
	for i in 30:
		guest.process(STEP, yaw, pitch)
		await physics_frame
	assert(client.actors[0].life == 5 and server.actors[0].life == 5)
	await face(0, 0.95)
	press(3, 64)
	await tick(1)
	assert(client.player.cut_time >= 0.0, "The cut must start in the local hands")
	await tick(9)
	assert(server.actors[0].life == 4 and client.actors[0].life == 4 and client.actors[0].hurt_left > 0)
	assert(client.player.contact_left > 0 and server.scores[3] == 1)
	assert(client.player.cut_time >= client.player.contact_time())
	await tick(40)
	assert(client.scores[3] == 1 and client.player.cut_time < 0)
	# Two cuts at once meet: nobody is hurt.
	await face(0, 1.0)
	press(3, 64)
	press(0, 64)
	await tick(11)
	assert("clash" in heard and client.player.clash_left > 0 and client.actors[0].clash_left > 0 and server.actors[0].life == 5)
	await tick(30)
	# The local player is cut and sees it on the hearts.
	await face(0, 0.95)
	press(0, 128)
	await tick(20)
	assert(server.actors[3].life == 3 and client.player.life == 3 and client.match_hud.hearts.health == 3)
	await tick(40)
	# One of three falls and the match goes on.
	await face(0, 0.95)
	server.actors[0].life = 1
	sync(false)
	press(3, 64)
	await tick(12)
	assert(client.actors[0].life == 0 and not client.actors[0].weapon.visible and server.running and client.running)
	assert(client.match_hud.count == "2/3")
	await tick(60)
	assert(client.actors[0].landed_down and client.actors[0].character.current_clip.begins_with("Traffic Fall"))
	assert(client.scores[3] == server.scores[3] and client.scores[3] == 1 + 1 + 2)
	press(0, 64 | 1 | 2, Vector2(0, -1))
	await tick(1)
	assert(server.actors[0].move_input == Vector2.ZERO and server.actors[0].cut_time < 0, "Nobody controls a fallen fighter")
	# The guest falls to the last rival and the copy ends with the server.
	server.actors[5].restart(Vector3(0, 0, 3), PI)
	server.actors[3].restart(Vector3(0, 0, 3.95), 0)
	controls[5].yaw = PI
	await tick(12)
	server.actors[3].life = 1
	press(5, 64)
	await tick(12)
	assert(server.finished and not server.running and not client.finished)
	assert(server.scores[5] == 1 + 2 + 3)
	sync(false)
	client.finish_replica()
	client.finish_replica()
	assert(client.finished and not client.running and client.overview.current)
	assert(places(client) == places(server) and places(server).size() == 3)
	await create_timer(1.3).timeout
	assert(client.result.visible and not client.result.won and client.result.note == "You finished 2nd\nYour score: 4")
	for arena in [server, client]:
		arena.get_parent().queue_free()
	await process_frame
	await full_room()
	print("TEST_RESULT: PASS")
	quit()

func full_room() -> void:
	var seats := range(6)
	server = open(0)
	client = open(2)
	host = Sync.new()
	guest = Sync.new()
	controls.clear()
	events.clear()
	host.presentation_event.connect(func(kind: String, data: Array): events.append([kind, data]))
	host.setup(server, true, seats, 0)
	guest.setup(client, false, seats, 2)
	for slot in seats:
		controls[slot] = {"move": Vector2(0.6, -0.8), "yaw": server.actors[slot].rotation.y, "pitch": 0.1 * slot, "held": 0, "edges": 64, "released": 0}
	yaw = guest.start_view().x
	sync(true)
	await tick(45)
	for slot in seats:
		assert(client.actors[slot].position.distance_to(server.actors[slot].position) < 0.9)
	var state := host.snapshot()
	var bare := var_to_bytes(state)
	state["finished"] = false
	state["match"] = server.match_state()
	var bytes := var_to_bytes(state)
	var packed := bytes.compress(FileAccess.COMPRESSION_FASTLZ).size()
	print("SNAPSHOT 6: ", bare.size(), " -> ", bare.compress(FileAccess.COMPRESSION_FASTLZ).size(), ", with match state ", bytes.size(), " -> ", packed)
	assert(packed < 1000, "One network message per snapshot")
	server.time_left = 0.01
	await tick(3)
	assert(server.finished and server.scores.max() == 0)
	client.finish_replica()
	await create_timer(1.3).timeout
	assert(client.result.title == "TIME'S UP!" and not client.result.won)
	for arena in [server, client]:
		arena.get_parent().queue_free()
	await process_frame
