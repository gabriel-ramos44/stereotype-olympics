extends Node3D
## On the Rocks. Pour or throw vodka to cut the ice, and the smaller piece sinks with everyone on it.
## Walking never breaks the ice. Each round ends with one left; a bear cuts the island when nobody does.
const Ice = preload("res://scripts/prototypes/lake/ice.gd")
const Props = preload("res://scripts/prototypes/lake/props.gd")
const Skater = preload("res://scripts/prototypes/lake/skater.gd")
const Bear = preload("res://scripts/prototypes/lake/bear.gd")
const Scenery = preload("res://scripts/prototypes/lake/scenery.gd")
const Effects = preload("res://scripts/prototypes/lake/effects.gd")
const Bot = preload("res://scripts/prototypes/lake/bot.gd")
const Championship = preload("res://scripts/multiplayer/championship.gd")
const COLORS = preload("res://scripts/minigames/japan_subway/subway_ticket.gd").RINGS
enum Phase {COUNTDOWN, PLAY, BREAK, DONE}
const COUNTDOWN := 3.0
const BREAK_TIME := 2.8
const TILT := deg_to_rad(52.0)
const RADII := {2: 6.2, 3: 6.7, 4: 7.1, 5: 7.8, 6: 8.4}
const PUSH_REACH := 1.5
const GRAB_REACH := 0.8
const FLIGHT := 0.6
const DROP_TIME := 0.35
## Plates wetted by a broken bottle.
const SPLASH := 3
const BEAR_WARNING := 2.0
const BEAR_SPEED := 9.0
const BEAR_REACH := 1.0

signal round_ended(winner: Skater)
signal fell(skater: Skater, cause: String, culprit: int)

@export_range(2, 6) var participant_count := 6
@export_range(1, 15) var rounds := 5
## Half the depth of the island. Zero follows the number of players.
@export var island_radius := 0.0
## Width over depth, so the island fills a wide screen.
@export var stretch := 1.55
@export var melt_time := 1.0
## Time that a cut piece trembles before it sinks.
@export var warn_time := 1.0
## Plates that a full bottle wets when poured.
@export var bottle_size := 12
@export var throw_range := 6.5
@export var push_speed := 3.5
@export var bear_time := 45.0
## Seconds until a bottle taken or lost is replaced.
@export var refill_time := 2.0
## Bottles beyond one for each player alive. Negative follows the number of players.
@export_range(-1, 6) var spare_bottles := -1
@export var pour_pace := 0.9
## Only for comparing. The agreed rules have no jump.
@export var jump_enabled := false
@export var match_seed := 0
var actors: Array[Skater] = []
var bots: Array[Bot] = []
var player: Skater
var phase := Phase.COUNTDOWN
var phase_left := COUNTDOWN
var round_index := 0
var round_clock := 0.0
var finished := false
var ice: Ice
var bottles: Array[Bottle] = []
var flyers: Array[Flyer] = []
var refill_left := 0.0
var bear := Bear.new()
var bear_left := 0.0
var bear_runs := 0
var bear_from := Vector2.ZERO
var bear_to := Vector2.ZERO
var bear_at := -1.0
var winner: Skater
var rng := RandomNumberGenerator.new()
var camera := Camera3D.new()
var scenery := Scenery.new()
var effects := Effects.new()
var hud: CanvasLayer

class Bottle:
	var at: Vector3
	var from: Vector3
	var vodka := 0
	var flight := 0.0
	var node: Node3D

class Flyer:
	var from: Vector3
	var to: Vector3
	var by := 0
	var time := 0.0
	var node: Node3D

func _ready() -> void:
	process_physics_priority = -5
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(90, 1, 90)
	shape.position.y = -0.5
	ground.add_child(shape)
	add_child(ground)
	add_child(bear)
	add_child(scenery)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 80.0
	add_child(camera)
	camera.make_current()
	add_child(effects)
	effects.setup(self)
	round_ended.connect(func(_winner):
		bear.loose = true
		ice.art.unmark())
	hud = preload("res://scripts/prototypes/lake/lake_hud.gd").new()
	hud.arena = self
	add_child(hud)
	preload("res://scripts/ui/practice_pause.gd").attach(self, start, func(): return not finished, tr("WASD: move\nRight click: pour vodka while you walk\nLeft click: throw the bottle, or push with empty hands\n2 to 6: number of players · J: jump (Space) on or off · R: restart"))
	build(participant_count)

func build(count: int) -> void:
	participant_count = clampi(count, 2, 6)
	for old in actors:
		remove_child(old)
		old.queue_free()
	actors.clear()
	var local := clampi(int(get_meta("local_slot", 0)), 0, participant_count - 1)
	for slot in participant_count:
		var skater := Skater.new()
		skater.slot = slot
		skater.team_id = slot
		skater.color = COLORS[slot]
		skater.is_player = slot == local
		skater.appearance = preload("res://scripts/characters/character_catalog.gd").for_slot("street_crossing", slot)
		add_child(skater)
		skater.push_requested.connect(resolve_push)
		skater.push_started.connect(func(source: Skater, direction: Vector3): source.push_pose.set_target(find_push_target(source, direction)))
		actors.append(skater)
	player = actors[local]
	camera.size = 2.0 * radius() * sin(TILT) + 2.6
	camera.rotation = Vector3(-TILT, 0, 0)
	camera.position = camera.basis.z * 40.0
	scenery.build(participant_count, RADII[participant_count])
	start()

func radius() -> float:
	return island_radius if island_radius > 0.0 else RADII[participant_count]

func extents() -> Vector2:
	return Vector2(radius() * stretch, radius())

## Every start is equally far from the next one, from the left side.
func starts() -> Array[Vector3]:
	var size := (radius() - 1.7) * Vector2(stretch, 1)
	var shortest := 0.0
	var longest := size.x * 2.0
	var turns := PackedFloat32Array()
	for i in 24:
		var gap := (shortest + longest) * 0.5
		turns = around(size, gap)
		if turns[-1] < TAU:
			shortest = gap
		else:
			longest = gap
	var result: Array[Vector3] = []
	for slot in participant_count:
		result.append(Ice.to_floor(Vector2.from_angle(PI + turns[slot]) * size))
	return result

## Angles reached by steps of one length along the oval, one for each player.
func around(size: Vector2, gap: float) -> PackedFloat32Array:
	var result := PackedFloat32Array([0.0])
	var turn := 0.0
	for slot in participant_count:
		var from := Vector2.from_angle(PI + turn) * size
		while turn < TAU and from.distance_to(Vector2.from_angle(PI + turn) * size) < gap:
			turn += 0.002
		result.append(turn)
	return result
func start() -> void:
	rng.seed = match_seed if match_seed else randi()
	bots.clear()
	for skater in actors:
		skater.score = 0
		skater.wins = 0
		skater.sunk = 0
		if skater != player and not has_meta("online"):
			bots.append(Bot.new(self, skater, rng.randi()))
	round_index = 0
	finished = false
	hud.reset()
	begin_round()

func begin_round() -> void:
	for item in bottles:
		item.node.queue_free()
	for item in flyers:
		item.node.queue_free()
	bottles.clear()
	flyers.clear()
	var before := ice
	ice = Ice.new()
	ice.melt_time = melt_time
	ice.warn_time = warn_time
	add_child(ice)
	ice.setup(extents(), rng.randi())
	ice.art.replace(before)
	effects.watch(ice.art)
	# One bottle for each, all at the same distance.
	var places := starts()
	for skater in actors:
		var at := places[skater.slot]
		skater.place(at + Vector3.UP * 0.02)
		var spot := at - at.normalized() * radius() * 0.45
		add_bottle(spot, bottle_size, spot + Vector3.UP * 0.24)
	for bot in bots:
		bot.reset()
	winner = null
	refill_left = refill_time
	round_clock = 0.0
	bear_left = bear_time
	bear_runs = 0
	bear_at = -1.0
	bear.hide()
	phase = Phase.COUNTDOWN
	phase_left = COUNTDOWN

func _unhandled_input(event: InputEvent) -> void:
	if has_meta("online"):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R:
			start()
		elif event.physical_keycode == KEY_SPACE:
			player.press_jump()
		elif event.physical_keycode == KEY_J:
			jump_enabled = not jump_enabled
			hud.announce(tr("JUMP ON") if jump_enabled else tr("JUMP OFF"))
		elif event.physical_keycode >= KEY_2 and event.physical_keycode <= KEY_6:
			build(event.physical_keycode - KEY_0)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		player.press_hit()

func read_player() -> void:
	var input := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))).limit_length()
	player.steer = Basis(Vector3.UP, camera.rotation.y) * Vector3(input.x, 0, input.y)
	player.pour_held = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	var mouse := get_viewport().get_mouse_position()
	var hit: Variant = Plane.PLANE_XZ.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if hit != null:
		player.aim = hit

func alive() -> Array[Skater]:
	return actors.filter(func(skater: Skater): return not skater.fallen)

func _physics_process(delta: float) -> void:
	if finished:
		return
	if not has_meta("online") and not has_meta("scripted"):
		read_player()
	if phase == Phase.PLAY:
		round_clock += delta
		for bot in bots:
			if not bot.skater.fallen:
				bot.tick(delta)
		for skater in alive():
			act(skater, delta)
		move_bear(delta)
		move_things(delta)
		refill(delta)
		ice.tick(delta)
		check_falls()
		return
	phase_left -= delta
	if phase_left > 0.0:
		return
	if phase == Phase.COUNTDOWN:
		phase = Phase.PLAY
		for skater in actors:
			skater.active = true
	elif round_index == rounds - 1:
		finish()
	else:
		round_index += 1
		begin_round()

func act(skater: Skater, delta: float) -> void:
	skater.hit_left = maxf(0.0, skater.hit_left - delta)
	skater.numb = maxf(0.0, skater.numb - delta)
	skater.blame = maxf(0.0, skater.blame - delta)
	if not jump_enabled:
		skater.jump_buffer = 0.0
	skater.pour_held = skater.pour_held and skater.vodka > 0
	var direction := skater.steer.limit_length()
	if direction.length_squared() > 0.001:
		skater.view_yaw = atan2(-direction.x, -direction.z)
	# Sliding feet hardly grip.
	var pace := 0.3 if skater.slide.length() > 1.0 else (pour_pace if skater.pour_held else 1.0)
	skater.move_input = Vector2(0, -direction.length() * pace)
	if skater.pour_held and skater.is_on_floor() and ice.wet(ice.plate_at(Ice.to_plane(skater.position)), skater.slot):
		skater.vodka -= 1
		if skater.vodka == 0:
			skater.empty_hands()
	if skater.hit_left > 0.0 and hit(skater):
		skater.hit_left = 0.0
	if skater.held == null and skater.numb <= 0.0:
		take_bottle(skater)

static func flat(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()

func landing(skater: Skater) -> Vector3:
	var offset := (skater.aim - skater.position) * Vector3(1, 0, 1)
	return skater.position * Vector3(1, 0, 1) + offset.limit_length(throw_range)

func hit(skater: Skater) -> bool:
	if skater.held:
		var item := Flyer.new()
		item.from = skater.position + Vector3.UP * 1.3
		item.to = landing(skater)
		item.by = skater.slot
		item.node = Props.bottle()
		item.node.position = item.from
		add_child(item.node)
		flyers.append(item)
		skater.empty_hands()
		skater.numb = 0.3
		return true
	var facing := Basis(Vector3.UP, skater.view_yaw) * Vector3.FORWARD
	var target := find_push_target(skater, facing)
	var way: Vector3 = target.position - skater.position if target else facing
	return skater.request_push(way * Vector3(1, 0, 1))

func find_push_target(source: Skater, direction: Vector3) -> Skater:
	var best: Skater
	var closest := INF
	for other in actors:
		if other == source or not other.active or other.protection_time > 0.0:
			continue
		var offset := (other.position - source.position) * Vector3(1, 0, 1)
		var distance := offset.length()
		var alignment := direction.dot(offset.normalized())
		if distance > PUSH_REACH or alignment < 0.2:
			continue
		if distance + (1.0 - alignment) * 0.2 < closest:
			closest = distance + (1.0 - alignment) * 0.2
			best = other
	return best

func resolve_push(source: Skater, direction: Vector3) -> void:
	if phase != Phase.PLAY:
		return
	var target := find_push_target(source, direction)
	source.push_pose.set_target(target)
	if target == null:
		source.cooldown = minf(source.cooldown, 0.35)
	elif target.receive_push(source, direction):
		target.shove(direction, push_speed, source.slot)
		effects.pushed(target.position)
		drop_bottle(target, direction)

func drop_bottle(skater: Skater, direction: Vector3) -> void:
	if skater.held == null:
		return
	var amount := skater.vodka
	skater.empty_hands()
	skater.numb = 0.6
	# It stays where the push happened while its owner slides away.
	add_bottle(skater.position * Vector3(1, 0, 1) - direction * 0.1, amount, skater.position + Vector3.UP)

func add_bottle(at: Vector3, amount: int, from := Vector3.INF) -> void:
	var item := Bottle.new()
	item.at = at
	item.from = from if from != Vector3.INF else at + Vector3.UP * 7.0
	item.vodka = amount
	item.flight = DROP_TIME
	item.node = Props.bottle()
	item.node.position = item.from
	add_child(item.node)
	bottles.append(item)

func take_bottle(skater: Skater) -> void:
	for item in bottles:
		if item.flight <= 0.0 and flat(item.at, skater.position) < GRAB_REACH:
			skater.hold(item.vodka)
			item.node.queue_free()
			bottles.erase(item)
			return

## New bottles keep coming, away from everyone and on ice that will stay.
func refill(delta: float) -> void:
	var around := bottles.size() + alive().filter(func(skater: Skater): return skater.held != null).size()
	var spare := spare_bottles if spare_bottles >= 0 else mini(participant_count - 2, 2)
	if around >= alive().size() + spare:
		refill_left = refill_time
		return
	refill_left -= delta
	if refill_left > 0.0:
		return
	refill_left = refill_time
	var gone := ice.doomed()
	var best := Vector2.INF
	var most := -1.0
	for i in 6:
		var plate := ice.plates[rng.randi_range(0, ice.plates.size() - 1)]
		if gone[plate.index]:
			continue
		var room := 3.0
		for skater in alive():
			room = minf(room, plate.center.distance_to(Ice.to_plane(skater.position)))
		if room > most:
			most = room
			best = plate.center
	if best != Vector2.INF:
		add_bottle(Ice.to_floor(best), bottle_size)

func move_things(delta: float) -> void:
	for item: Bottle in bottles.duplicate():
		item.flight = maxf(0.0, item.flight - delta)
		var part := 1.0 - item.flight / DROP_TIME
		item.node.position = item.from.lerp(item.at + Vector3.UP * 0.24, part)
		if item.flight <= 0.0 and not ice.supports(Ice.to_plane(item.at), 0.05):
			effects.splash(item.at)
			item.node.queue_free()
			bottles.erase(item)
	for item: Flyer in flyers.duplicate():
		item.time += delta
		var part := minf(1.0, item.time / FLIGHT)
		item.node.position = item.from.lerp(item.to, part) + Vector3.UP * sin(part * PI) * 1.8
		# Spins facing the camera, which always shows its outline.
		item.node.rotation = camera.rotation + Vector3(0, 0, part * 11.0)
		if part >= 1.0:
			effects.smash(item.to, not ice.splash(Ice.to_plane(item.to), SPLASH).is_empty())
			for plate in ice.splash(Ice.to_plane(item.to), SPLASH):
				ice.wet(plate, item.by)
			item.node.queue_free()
			flyers.erase(item)

## The bear runs over the middle of what is left, always on the announced way.
func move_bear(delta: float) -> void:
	if bear_at < 0.0:
		var before := bear_left
		bear_left -= delta
		if before > BEAR_WARNING and bear_left <= BEAR_WARNING:
			plan_bear()
		if bear_left <= 0.0:
			bear_at = 0.0
			bear.show()
		return
	var length := bear_from.distance_to(bear_to)
	bear_at += BEAR_SPEED * delta
	var at := bear_from.move_toward(bear_to, bear_at)
	bear.position = Ice.to_floor(at)
	ice.wet(ice.plate_at(at), -1)
	var way := (bear_to - bear_from).normalized()
	for skater in alive():
		var offset := Ice.to_plane(skater.position) - at
		if offset.length() < BEAR_REACH and skater.slide.length() < 2.0:
			var side := way.orthogonal() * (1.0 if offset.dot(way.orthogonal()) >= 0.0 else -1.0)
			var direction := Ice.to_floor((side + way * 0.4).normalized())
			skater.shove(direction, push_speed, -1)
			drop_bottle(skater, direction)
	if bear_at >= length:
		bear_at = -1.0
		bear.hide()
		ice.mark([])
		bear_runs += 1
		bear_left = BEAR_WARNING + maxf(1.0, 4.0 - bear_runs)

func plan_bear() -> void:
	var rest := PackedInt32Array()
	var gone := ice.doomed()
	for plate in ice.plates:
		if not gone[plate.index]:
			rest.append(plate.index)
	var middle := Vector2.ZERO
	for i in rest:
		middle += ice.plates[i].center / rest.size()
	# The closest plate to the middle, so that every run melts something.
	var aim := middle
	var closest := INF
	for i in rest:
		var distance := ice.plates[i].center.distance_to(middle)
		if distance < closest:
			closest = distance
			aim = ice.plates[i].center
	var way := Vector2.from_angle(rng.randf() * TAU)
	# Far enough to come from outside the screen, wherever the middle is now.
	var reach := 2.0 / (way / extents()).length() + 3.0
	bear_from = aim - way * reach
	bear_to = aim + way * reach
	bear.rotation.y = atan2(-way.x, -way.y)
	bear.prepare(bear_from, bear_to, ice)
	ice.art.point_to(way)
	var list: Array[Ice.Plate] = []
	for i in int(bear_from.distance_to(bear_to) / 0.15):
		var plate := ice.plate_at(bear_from + way * i * 0.15)
		if plate and plate.state != Ice.HOLE and plate not in list:
			list.append(plate)
	ice.mark(list)
	if bear_runs == 0:
		hud.announce(tr("BEAR!"))

func check_falls() -> void:
	var out: Array[Skater] = []
	for skater in alive():
		if skater.position.y < 0.08 and not ice.supports(Ice.to_plane(skater.position)):
			out.append(skater)
	if out.is_empty():
		return
	# Whoever falls in the same moment shares the place.
	var before := participant_count - alive().size()
	for skater in out:
		var plate := ice.plate_at(Ice.to_plane(skater.position))
		var cause := "walk"
		var culprit := -2
		if skater.blame > 0.0:
			cause = "push"
			culprit = skater.pusher
		elif plate and plate.left > -0.05:
			cause = "cut" if plate.cut else "melt"
			culprit = plate.by
		if culprit >= 0 and culprit != skater.slot:
			actors[culprit].sunk += 1
		skater.score += before
		skater.fall()
		fell.emit(skater, cause, culprit)
	var left := alive()
	if left.size() > 1:
		return
	if left.size() == 1:
		winner = left[0]
		winner.score += participant_count
		winner.wins += 1
		winner.stop()
	phase = Phase.BREAK
	phase_left = BREAK_TIME
	round_ended.emit(winner)

func finish() -> void:
	finished = true
	phase = Phase.DONE
	hud.show_result(Championship.place_of(match_report(), player.slot))

func match_report() -> Array:
	return actors.map(func(skater: Skater): return {"slot": skater.slot, "order": [skater.score, skater.wins], "value": skater.score, "share": 1.0 if skater.score > 0 else 0.0})
