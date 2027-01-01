extends Node3D
## Counterfeit factory. Gates closed: fill boxes and throw junk at rival machines.
## Gates open: load boxes onto the platform, from any pile. Only loaded boxes count, and the most wins.
const Kit = preload("res://scripts/prototypes/factory/kit.gd")
const Layout = preload("res://scripts/prototypes/factory/layout.gd")
const Station = preload("res://scripts/prototypes/factory/station.gd")
const Worker = preload("res://scripts/prototypes/factory/worker.gd")
const Bot = preload("res://scripts/prototypes/factory/bot.gd")
const Championship = preload("res://scripts/multiplayer/championship.gd")
const COLORS = preload("res://scripts/minigames/japan_subway/subway_ticket.gd").RINGS
enum Phase {COUNTDOWN, CLOSED, OPEN, RESET, DONE}
const COUNTDOWN := 3.0
## The crane takes the platform away and everyone back to the own station.
const RESET_TIME := 2.2
const LOAD_REACH := 1.05
const BOX_REACH := 1.3
const PUSH_REACH := 1.5
const FLIGHT := 0.7
const DROP_TIME := 0.35
## Few rivals leave little to fight over, so the crane drops extra boxes between the stations.
const SPARES := {2: 3, 3: 1}

signal box_loaded(worker: Worker)
signal round_ended

@export_range(2, 6) var participant_count := 6
@export_range(1, 20) var rounds := 8
@export_range(5.0, 60.0) var closed_time := 15.0
@export_range(5.0, 60.0) var open_time := 15.0
## Speed with one, two and three boxes. Its size is the tallest stack.
@export var carry_speeds: Array[float] = [3.0, 2.2, 1.5]
## Zero follows the number of players.
@export var floor_radius := 0.0
@export_range(0.0, 1.0) var knockdown_chance := 0.2
## Boxes without an owner on each spot when the gates open. Negative follows the number of players.
@export_range(-1, 6) var spare_boxes := -1
@export var junk_enabled := true
@export var match_seed := 0
var actors: Array[Worker] = []
var stations: Array[Station] = []
var bots: Array[Bot] = []
var player: Worker
var phase := Phase.COUNTDOWN
var phase_left := COUNTDOWN
var round_index := 0
var finished := false
var boxes: Array[FloorBox] = []
var flyers: Array[Flyer] = []
var loaded: Array[MeshInstance3D] = []
var lift_from: Array[Vector3] = []
var rng := RandomNumberGenerator.new()
var layout: Layout
var platform := Node3D.new()
var camera := Camera3D.new()
var hud: CanvasLayer

class FloorBox:
	var at: Vector3
	var from: Vector3
	var home := 0
	var flight := 0.0
	var node: MeshInstance3D

class Flyer:
	var from: Vector3
	var to: Station
	var thrower: Worker
	var time := 0.0
	var node: MeshInstance3D

func _ready() -> void:
	process_physics_priority = -5
	var deck := CylinderMesh.new()
	deck.top_radius = Layout.PLATFORM
	deck.bottom_radius = Layout.PLATFORM
	deck.height = 0.3
	var plate := MeshInstance3D.new()
	plate.mesh = deck
	plate.position.y = 0.15
	plate.material_override = Kit.paint(Color("3a4656"))
	platform.add_child(plate)
	for side in [-1.0, 1.0]:
		Kit.block(platform, Vector3(0.06, 9, 0.06), Vector3(side * Layout.PLATFORM * 0.9, 4.6, 0), Color("232c38"))
	add_child(platform)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 80.0
	add_child(camera)
	camera.make_current()
	hud = preload("res://scripts/prototypes/factory/factory_hud.gd").new()
	hud.arena = self
	add_child(hud)
	preload("res://scripts/ui/practice_pause.gd").attach(self, start, func(): return not finished, tr("WASD: move\nRight click: take or put\nLeft click: push, throw a part at the machine under the cursor, or put the boxes down\n2 to 6: number of players · J: junk on or off · R: restart"))
	build(participant_count)

## Stations depend on how many play, so another number rebuilds the floor.
func build(count: int) -> void:
	participant_count = clampi(count, 2, 6)
	for old: Node in stations + actors:
		remove_child(old)
		old.queue_free()
	if layout:
		remove_child(layout)
		layout.queue_free()
	stations.clear()
	actors.clear()
	layout = Layout.new()
	add_child(layout)
	var local := clampi(int(get_meta("local_slot", 0)), 0, participant_count - 1)
	var radius: float = floor_radius if floor_radius > 0.0 else Layout.RADII[participant_count]
	layout.setup(participant_count, radius, Layout.turn(local, participant_count))
	for slot in participant_count:
		var station := Station.new()
		add_child(station)
		station.setup(slot, participant_count, radius, COLORS[slot])
		station.sign_label.visible = slot != local
		stations.append(station)
		var worker := Worker.new()
		worker.slot = slot
		worker.team_id = slot
		worker.color = COLORS[slot]
		worker.is_player = slot == local
		worker.appearance = preload("res://scripts/characters/character_catalog.gd").for_slot("street_crossing", slot)
		add_child(worker)
		worker.push_requested.connect(resolve_push)
		worker.push_started.connect(func(source: Worker, direction: Vector3): source.push_pose.set_target(find_push_target(source, direction)))
		worker.pushed.connect(on_pushed.bind(worker))
		actors.append(worker)
	player = actors[local]
	# The own station is always at the bottom of the screen.
	camera.size = Layout.view_size(radius)
	camera.rotation = Vector3(-Layout.TILT, Layout.turn(local, participant_count), 0)
	camera.position = camera.basis.z * 40.0 + Basis(Vector3.UP, camera.rotation.y) * Vector3(0, 0, -0.7)
	start()

func start() -> void:
	rng.seed = match_seed if match_seed else randi()
	clear_floor()
	var sequence: Array[int] = []
	while sequence.size() < 600:
		sequence.append_array(shuffled())
	var orders: Array[Array] = []
	for i in 80:
		orders.append(shuffled().slice(0, 3))
	bots.clear()
	for i in actors.size():
		stations[i].reset(sequence, orders)
		stations[i].load_belt(0)
		stations[i].open_gate(false)
		actors[i].score = 0
		actors[i].hits = 0
		actors[i].stolen = 0
		actors[i].found = 0
		actors[i].empty_hands()
		actors[i].position = stations[i].to_global(Station.SPAWN)
		actors[i].stop()
		face_belt(actors[i])
		if actors[i] != player and not has_meta("online"):
			bots.append(Bot.new(self, actors[i], rng.randi()))
	round_index = 0
	finished = false
	phase = Phase.COUNTDOWN
	phase_left = COUNTDOWN
	hud.reset()

## All five parts in a random order, so none of them is ever missing for long.
func shuffled() -> Array[int]:
	var bag: Array[int] = []
	bag.assign(range(Kit.KINDS))
	for i in range(bag.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var kind := bag[i]
		bag[i] = bag[j]
		bag[j] = kind
	return bag

func face_belt(worker: Worker) -> void:
	var out := stations[worker.slot].global_basis.z
	worker.view_yaw = atan2(-out.x, -out.z)
	worker.visual.rotation.y = worker.view_yaw + PI

func clear_floor() -> void:
	for item in boxes:
		item.node.queue_free()
	for item in flyers:
		item.node.queue_free()
	for item in loaded:
		item.queue_free()
	boxes.clear()
	flyers.clear()
	loaded.clear()

func last_round() -> bool:
	return round_index == rounds - 1

func box_value() -> int:
	return 2 if last_round() else 1

func belt_speed() -> float:
	return 0.8 + 0.07 * round_index

func _unhandled_input(event: InputEvent) -> void:
	if has_meta("online"):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R:
			start()
		elif event.physical_keycode == KEY_J:
			junk_enabled = not junk_enabled
			hud.announce(tr("JUNK ON") if junk_enabled else tr("JUNK OFF"))
		elif event.physical_keycode >= KEY_2 and event.physical_keycode <= KEY_6:
			build(event.physical_keycode - KEY_0)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			player.use_held = event.pressed
			if event.pressed:
				player.press_use()
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			player.press_hit()

func read_player() -> void:
	var input := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length()
	player.steer = Basis(Vector3.UP, camera.rotation.y) * Vector3(input.x, 0, input.y)
	player.aim = station_at(get_viewport().get_mouse_position())

## The rival machine closest to a point of the screen.
func station_at(point: Vector2) -> int:
	var best := -1
	var closest := INF
	for station in stations:
		var distance := camera.unproject_position(station.machine_top()).distance_to(point)
		if station.slot != player.slot and distance < closest:
			closest = distance
			best = station.slot
	return best

func _physics_process(delta: float) -> void:
	if finished:
		return
	if not has_meta("online") and not has_meta("scripted"):
		read_player()
	phase_left = maxf(0.0, phase_left - delta)
	if phase in [Phase.CLOSED, Phase.OPEN]:
		for bot in bots:
			bot.tick(delta)
		for worker in actors:
			act(worker, delta)
	if phase == Phase.CLOSED:
		for station in stations:
			station.tick(delta, belt_speed())
	elif phase == Phase.RESET:
		carry_back()
	move_things(delta)
	if phase == Phase.OPEN and nothing_left():
		phase_left = minf(phase_left, 1.0)
	if phase_left <= 0.0:
		advance()

func advance() -> void:
	match phase:
		Phase.COUNTDOWN:
			close_gates()
		Phase.CLOSED:
			open_gates()
		Phase.OPEN:
			if last_round():
				finish()
			else:
				begin_reset()
		Phase.RESET:
			round_index += 1
			for item in loaded:
				item.queue_free()
			loaded.clear()
			for station in stations:
				station.load_belt(round_index * 60)
			for worker in actors:
				worker.position = stations[worker.slot].to_global(Station.SPAWN)
				worker.stop()
				face_belt(worker)
			close_gates()

## The platform does not wait when every box is already on it.
func nothing_left() -> bool:
	return boxes.is_empty() and stations.all(func(station: Station): return station.pile == 0) and not actors.any(func(worker: Worker): return worker.box)

func close_gates() -> void:
	phase = Phase.CLOSED
	phase_left = closed_time
	for i in actors.size():
		stations[i].open_gate(false)
		actors[i].active = true

func open_gates() -> void:
	phase = Phase.OPEN
	phase_left = open_time
	for item in flyers:
		item.node.queue_free()
	flyers.clear()
	for worker in actors:
		worker.empty_hands()
		stations[worker.slot].set_jam(false)
		stations[worker.slot].open_gate(true)
	drop_spares()
	hud.announce(tr("LAST TRUCK! x2") if last_round() else tr("GATES OPEN!"))

## Whatever was not loaded returns to the pile it came from.
func begin_reset() -> void:
	phase = Phase.RESET
	phase_left = RESET_TIME
	lift_from.clear()
	for item in boxes:
		if item.home >= 0:
			stations[item.home].set_pile(stations[item.home].pile + 1)
		item.node.queue_free()
	boxes.clear()
	for worker in actors:
		for home in worker.boxes.filter(func(from: int): return from >= 0):
			stations[home].set_pile(stations[home].pile + 1)
		worker.empty_hands()
		worker.stop()
		worker.play_clip("Jump")
		lift_from.append(worker.position)

func carry_back() -> void:
	var part := smoothstep(0.1, 0.85, 1.0 - phase_left / RESET_TIME)
	for i in actors.size():
		var to := stations[i].to_global(Station.SPAWN)
		actors[i].position = lift_from[i].lerp(to, part) + Vector3.UP * sin(part * PI) * 3.0

func act(worker: Worker, delta: float) -> void:
	worker.use_left = maxf(0.0, worker.use_left - delta)
	worker.hit_left = maxf(0.0, worker.hit_left - delta)
	worker.lifting = maxf(0.0, worker.lifting - delta)
	var station := stations[worker.slot]
	if worker.knockdown_time > 0.0:
		worker.move_input = Vector2.ZERO
		station.clearing = 0.0
		return
	var direction := worker.steer.limit_length()
	if direction.length_squared() > 0.001:
		worker.view_yaw = atan2(-direction.x, -direction.z)
	var pace := 0.0 if worker.lifting > 0.0 else (carry_speeds[worker.boxes.size() - 1] / 5.0 if worker.box else 1.0)
	worker.move_input = Vector2(0, -direction.length() * pace)
	if phase == Phase.CLOSED and station.jammed and worker.use_held and station.near_machine(station.to_local(worker.position)):
		station.clear_jam(delta)
		worker.use_left = 0.0
	else:
		station.clearing = 0.0
	if worker.use_left > 0.0 and use(worker):
		worker.use_left = 0.0
	if worker.hit_left > 0.0 and hit(worker):
		worker.hit_left = 0.0

static func flat(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()

## What the take-or-put button would do now. Empty when there is nothing in reach.
func target_of(worker: Worker) -> Dictionary:
	var station := stations[worker.slot]
	var local := station.to_local(worker.position)
	if phase == Phase.CLOSED:
		if station.near_machine(local):
			if station.jammed:
				return {"kind": "clear", "at": station.machine_top()}
			if worker.part >= 0:
				return {"kind": "feed", "at": station.machine_top()}
		var part := station.nearest_part(local)
		if part:
			return {"kind": "part", "part": part, "at": part.node.global_position}
	elif phase == Phase.OPEN:
		if worker.box and flat(worker.position, Vector3.ZERO) < Layout.PLATFORM + LOAD_REACH:
			return {"kind": "load", "at": Vector3.UP * 0.4}
		if worker.boxes.size() >= carry_speeds.size():
			return {}
		var best := {}
		var closest := INF
		for item in boxes:
			var distance := flat(worker.position, item.at)
			if item.flight <= 0.0 and distance < BOX_REACH and distance < closest:
				closest = distance
				best = {"kind": "box", "box": item, "at": item.at + Vector3.UP * 0.3}
		for other in stations:
			var distance := flat(worker.position, other.to_global(Station.PILE))
			if other.pile > 0 and distance < Station.PILE_REACH and distance < closest:
				closest = distance
				best = {"kind": "pile", "station": other, "at": other.to_global(Station.PILE) + Vector3.UP * 0.6}
		return best
	return {}

func use(worker: Worker) -> bool:
	var target := target_of(worker)
	match target.get("kind", ""):
		"feed":
			var result := stations[worker.slot].feed(worker.part)
			worker.empty_hands()
			if result == Station.Feed.BOXED:
				burst(stations[worker.slot].to_global(Station.PILE) + Vector3.UP * 0.6, Kit.CARDBOARD)
			elif result == Station.Feed.WRONG:
				burst(target.at, Color("4a3b30"))
		"part":
			worker.hold_part(target.part.kind)
			stations[worker.slot].take(target.part)
		"load":
			load_boxes(worker)
		"box":
			worker.hold_box(target.box.home)
			target.box.node.queue_free()
			boxes.erase(target.box)
		"pile":
			target.station.set_pile(target.station.pile - 1)
			worker.hold_box(target.station.slot)
		_:
			return false
	return true

func load_boxes(worker: Worker) -> void:
	for home in worker.boxes:
		worker.score += box_value()
		worker.stolen += int(home >= 0 and home != worker.slot)
		worker.found += int(home < 0)
		# The colour shows who loaded it.
		var item := Kit.box(worker.color)
		var i := loaded.size()
		item.position = Vector3((i % 3 - 1) * 0.56, 0.52 + (i / 9) * 0.45, ((i / 3) % 3 - 1) * 0.56)
		platform.add_child(item)
		loaded.append(item)
		burst(item.position, worker.color)
	worker.empty_hands()
	stations[worker.slot].show_score(worker.score)
	box_loaded.emit(worker)

## The stack spreads around the direction it falls to.
func drop_boxes(worker: Worker, direction: Vector3) -> void:
	var homes := worker.boxes.duplicate()
	worker.empty_hands()
	for i in homes.size():
		drop_box(worker, homes[i], direction.rotated(Vector3.UP, (i - (homes.size() - 1) * 0.5) * 0.8) * 0.9)

func drop_box(worker: Worker, home: int, offset: Vector3) -> void:
	var item := FloorBox.new()
	item.home = home
	item.from = worker.position + Vector3.UP
	item.at = worker.position + offset
	var reach := flat(item.at, Vector3.ZERO)
	if reach > Layout.rail_at(layout.radius) - 0.3 or reach < Layout.PLATFORM + 0.5:
		item.at = worker.position
	item.at.y = 0.0
	item.flight = DROP_TIME
	add_box(item)

func add_box(item: FloorBox) -> void:
	item.node = Kit.box(Kit.CARDBOARD if item.home >= 0 else Kit.SPARE)
	item.node.position = item.from
	add_child(item.node)
	boxes.append(item)

## Halfway between neighbours, so nobody is closer. Two players get a single spot, on a random side.
func drop_spares() -> void:
	var amount: int = spare_boxes if spare_boxes >= 0 else SPARES.get(participant_count, 0)
	var first := rng.randi_range(0, participant_count - 1)
	for i in (1 if participant_count == 2 else participant_count):
		var out := Basis(Vector3.UP, Layout.turn(first + i, participant_count) + PI / participant_count)
		for j in amount:
			var item := FloorBox.new()
			item.home = -1
			item.at = out * Vector3((j - (amount - 1) * 0.5) * 0.65, 0, Layout.rail_at(layout.radius) - 1.0)
			item.from = item.at + Vector3.UP * 9.0
			item.flight = DROP_TIME
			add_box(item)

func hit(worker: Worker) -> bool:
	if worker.box:
		drop_boxes(worker, Basis(Vector3.UP, worker.view_yaw) * Vector3.FORWARD)
		return true
	if worker.part >= 0:
		if not junk_enabled or phase != Phase.CLOSED or worker.aim < 0 or worker.aim == worker.slot:
			return false
		var item := Flyer.new()
		item.from = worker.position + Vector3.UP * 1.2
		item.to = stations[worker.aim]
		item.thrower = worker
		item.node = Kit.part(worker.part)
		item.node.position = item.from
		add_child(item.node)
		flyers.append(item)
		worker.empty_hands()
		return true
	var facing := Basis(Vector3.UP, worker.view_yaw) * Vector3.FORWARD
	var target := find_push_target(worker, facing)
	var aim: Vector3 = target.position - worker.position if target else facing
	return worker.request_push(Vector3(aim.x, 0, aim.z))

func find_push_target(source: Worker, direction: Vector3) -> Worker:
	var best: Worker
	var closest := INF
	for other in actors:
		if other == source or not other.active or other.protection_time > 0.0:
			continue
		var offset := other.position - source.position
		offset.y = 0
		var distance := offset.length()
		var alignment := direction.dot(offset.normalized())
		if distance > PUSH_REACH or alignment < 0.2 or not has_sight(source, other):
			continue
		if distance + (1.0 - alignment) * 0.2 < closest:
			closest = distance + (1.0 - alignment) * 0.2
			best = other
	return best

func has_sight(source: Worker, target: Worker) -> bool:
	var query := PhysicsRayQueryParameters3D.create(source.global_position + Vector3.UP * 0.8, target.global_position + Vector3.UP * 0.8, 3)
	query.exclude = [source.get_rid()]
	var found := get_world_3d().direct_space_state.intersect_ray(query)
	return found.is_empty() or found.collider == target

func resolve_push(source: Worker, direction: Vector3) -> void:
	if phase != Phase.OPEN:
		return
	var target := find_push_target(source, direction)
	source.push_pose.set_target(target)
	if target == null:
		source.cooldown = minf(source.cooldown, 0.35)
		return
	target.receive_push(source, direction, rng.randf() < knockdown_chance, rng.randi_range(0, 2))

func on_pushed(source: Worker, worker: Worker) -> void:
	if worker.box:
		var away := worker.position - source.position
		away.y = 0
		drop_boxes(worker, away.normalized())

func move_things(delta: float) -> void:
	for item in boxes:
		item.flight = maxf(0.0, item.flight - delta)
		var part := 1.0 - item.flight / DROP_TIME
		item.node.position = item.from.lerp(item.at + Vector3.UP * 0.22, part) + Vector3.UP * sin(part * PI) * 0.4
	for item: Flyer in flyers.duplicate():
		item.time += delta
		var part := minf(1.0, item.time / FLIGHT)
		item.node.position = item.from.lerp(item.to.machine_top(), part) + Vector3.UP * sin(part * PI) * 2.4
		item.node.rotation = Vector3(part * 9.0, part * 6.0, 0)
		if part >= 1.0:
			if item.to.strike():
				item.thrower.hits += 1
			burst(item.node.position, Color("4a3b30"))
			item.node.queue_free()
			flyers.erase(item)

func finish() -> void:
	finished = true
	phase = Phase.DONE
	for worker in actors:
		worker.stop()
	round_ended.emit()
	hud.show_result(Championship.place_of(match_report(), player.slot))

func match_report() -> Array:
	return actors.map(func(worker: Worker): return {"slot": worker.slot, "order": [worker.score, stations[worker.slot].made], "value": worker.score, "share": 1.0 if worker.score > 0 else 0.0})

func burst(at: Vector3, color: Color) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var bits := CPUParticles3D.new()
	bits.emitting = false
	bits.one_shot = true
	bits.explosiveness = 1.0
	bits.amount = 12
	bits.lifetime = 0.5
	bits.direction = Vector3.UP
	bits.spread = 60.0
	bits.initial_velocity_min = 1.5
	bits.initial_velocity_max = 3.5
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.13
	bit.material = Kit.paint(color)
	bits.mesh = bit
	bits.position = at
	add_child(bits)
	bits.finished.connect(bits.queue_free)
	bits.emitting = true

func _process(delta: float) -> void:
	for station in stations:
		station.present(delta, phase in [Phase.OPEN, Phase.RESET, Phase.DONE])
	var height := 0.0
	if phase == Phase.COUNTDOWN:
		height = 16.0
	elif phase == Phase.CLOSED:
		height = 16.0 * smoothstep(0.0, 1.5, phase_left)
	elif phase == Phase.RESET:
		height = 16.0 * smoothstep(0.1, 0.8, 1.0 - phase_left / RESET_TIME)
	platform.position.y = height
	platform.visible = height < 16.0
