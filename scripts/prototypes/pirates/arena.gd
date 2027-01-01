extends Node3D
## Gold fight between motorboats. Whoever ends with the most gold wins; a sunk boat drops half and returns.
const Bay = preload("res://scripts/prototypes/pirates/bay.gd")
const Boat = preload("res://scripts/prototypes/pirates/boat.gd")
const Bot = preload("res://scripts/prototypes/pirates/bot.gd")
const Championship = preload("res://scripts/multiplayer/championship.gd")
const COLORS = preload("res://scripts/minigames/japan_subway/subway_ticket.gd").RINGS
const Settings = preload("res://scripts/settings.gd")
const SHOT_SPEED := 50.0
const GRAVITY := 18.0
const REACH := 80.0
const RESPAWN := 3.0
const PROTECTION := 2.0
const CHESTS := 8
const CHEST_VALUE := 10
const CHEST_EVERY := 2.0
const GRAB := 2.7
## The large treasure pays every boat inside its ring until it runs out.
const HOARD_AT := 60.0
const HOARD_VALUE := 60
const HOARD_RADIUS := 9.0
const HOARD_STEP := 0.5
const HOARD_SHARE := 2
const MOUSE := 0.0022
signal round_ended

@export_range(1, 6) var participant_count := 6
@export_range(10, 600) var round_duration := 180
@export var match_seed := 0
var actors: Array[Boat] = []
var player: Boat
var bots: Array[Bot] = []
var balls: Array[Ball] = []
var chests: Array[Chest] = []
var hoard := 0
var hoard_shown := false
var hoard_clock := 0.0
var chest_clock := 0.0
var countdown_left := 0.0
var time_left := 0.0
var elapsed := 0.0
var finished := false
var rng := RandomNumberGenerator.new()
var bay := Bay.new()
var camera := Camera3D.new()
var yaw := 0.0
var pitch := -0.14
var shake := 0.0
var clock := 0.0
var firing := false
var crown := MeshInstance3D.new()
var treasure := Node3D.new()
var hud: CanvasLayer

class Ball:
	var at: Vector3
	var last: Vector3
	var velocity: Vector3
	var shooter: Boat
	var node: MeshInstance3D

class Chest:
	var at: Vector3
	var from: Vector3
	var value := 0
	## A dropped chest flies out before anyone can take it.
	var flight := 0.0
	var node: MeshInstance3D

func _ready() -> void:
	add_child(bay)
	for slot in participant_count:
		var boat := Boat.new()
		add_child(boat)
		boat.setup(slot, COLORS[slot])
		actors.append(boat)
	player = actors[clampi(int(get_meta("local_slot", 0)), 0, participant_count - 1)]
	player.tag.hide()
	var ring := CylinderMesh.new()
	ring.top_radius = 0.65
	ring.bottom_radius = 0.42
	ring.height = 0.5
	ring.radial_segments = 6
	crown.mesh = ring
	crown.material_override = Bay.paint(Color("ffd35a"))
	add_child(crown)
	build_treasure()
	camera.fov = 72
	camera.far = 400
	add_child(camera)
	camera.make_current()
	hud = preload("res://scripts/prototypes/pirates/pirate_hud.gd").new()
	hud.arena = self
	add_child(hud)
	preload("res://scripts/ui/practice_pause.gd").attach(self, start, func(): return not finished, tr("WASD: steer the boat\nMouse: aim · Left click: fire\nR: restart · Esc: pause")).opened.connect(func(): firing = false)
	start()

func build_treasure() -> void:
	var pile := BoxMesh.new()
	pile.size = Vector3(3.4, 2.4, 2.4)
	var box := MeshInstance3D.new()
	box.mesh = pile
	box.position.y = 0.8
	box.material_override = Bay.paint(Color("ffc531"))
	treasure.add_child(box)
	var edge := TorusMesh.new()
	edge.inner_radius = HOARD_RADIUS - 0.35
	edge.outer_radius = HOARD_RADIUS
	edge.rings = 48
	edge.ring_segments = 6
	var line := MeshInstance3D.new()
	line.mesh = edge
	line.position.y = 0.5
	line.material_override = Bay.paint(Color("ffd35a"))
	line.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	treasure.add_child(line)
	add_child(treasure)

func start() -> void:
	rng.seed = match_seed if match_seed else randi()
	for ball in balls:
		ball.node.queue_free()
	for chest in chests:
		chest.node.queue_free()
	balls.clear()
	chests.clear()
	bots.clear()
	for boat in actors:
		var at := Bay.spawn(boat.slot)
		boat.place(at, heading_to_centre(at))
		boat.gold = 0
		boat.sinks = 0
		boat.protected = 0.0
		if not has_meta("online") and boat != player:
			bots.append(Bot.new(self, boat, rng.randi()))
	for i in CHESTS:
		add_chest()
	hoard = 0
	hoard_shown = false
	treasure.hide()
	chest_clock = 0.0
	elapsed = 0.0
	countdown_left = 3.0
	time_left = round_duration
	finished = false
	firing = false
	yaw = player.yaw
	pitch = -0.14
	shake = 0.0
	hud.reset()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func heading_to_centre(at: Vector3) -> float:
	return atan2(at.x, at.z)

func _unhandled_input(event: InputEvent) -> void:
	if has_meta("online"):
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		start()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var turn: Vector2 = event.relative * MOUSE * Settings.mouse_speed
		yaw -= turn.x
		pitch = clampf(pitch - turn.y, -0.7, 0.2)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not finished:
		if event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			firing = event.pressed

func _physics_process(delta: float) -> void:
	if not has_meta("online"):
		read_player()
	step(delta)

func read_player() -> void:
	player.throttle = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	player.steer = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	player.trigger = firing
	player.aim = look_target(player, eye(player.at), look())

## One step of the whole match, from the commands of each boat.
func step(delta: float) -> void:
	if countdown_left > 0.0:
		countdown_left = maxf(0.0, countdown_left - delta)
		return
	if not finished:
		elapsed += delta
		time_left = maxf(0.0, time_left - delta)
		for bot in bots:
			bot.tick(delta)
	for boat in actors:
		if finished:
			boat.throttle = 0.0
			boat.steer = 0.0
			boat.trigger = false
		if boat.afloat():
			boat.tick(delta)
			if boat.trigger and boat.reload <= 0.0:
				fire(boat)
		else:
			boat.sunk -= delta
			if boat.sunk <= 0.0 and not finished:
				respawn(boat)
			else:
				boat.sunk = maxf(boat.sunk, 0.001)
	separate()
	move_balls(delta)
	if finished:
		return
	collect(delta)
	if time_left <= 0.0:
		finish()

## Rocks, the shore and other boats push along the line between the circles.
func separate() -> void:
	for boat in actors:
		if not boat.afloat():
			continue
		for spot: Vector3 in boat.spots():
			for rock in Bay.ROCKS:
				push(boat, spot - rock.at, rock.radius + Boat.WIDTH)
			var reach := spot.length()
			if reach > Bay.RADIUS - Boat.WIDTH:
				bounce(boat, -spot / reach, reach - Bay.RADIUS + Boat.WIDTH)
	for i in actors.size():
		for j in range(i + 1, actors.size()):
			var a := actors[i]
			var b := actors[j]
			if a.afloat() and b.afloat() and a.at.distance_squared_to(b.at) < 49.0:
				ram(a, b)

func push(boat: Boat, offset: Vector3, room: float) -> void:
	var distance := offset.length()
	if distance < room:
		bounce(boat, offset / distance if distance > 0.01 else Vector3.RIGHT, room - distance)

func bounce(boat: Boat, normal: Vector3, depth: float) -> void:
	boat.at += normal * depth
	var into := boat.velocity.dot(normal)
	if into < 0.0:
		boat.velocity -= normal * into * 1.35
		if boat == player and into < -6.0:
			shake = maxf(shake, 0.25)

func ram(a: Boat, b: Boat) -> void:
	var deepest := 0.0
	var normal := Vector3.ZERO
	for one: Vector3 in a.spots():
		for two: Vector3 in b.spots():
			var offset := one - two
			var depth := Boat.WIDTH * 2.0 - offset.length()
			if depth > deepest:
				deepest = depth
				normal = offset.normalized() if offset.length() > 0.01 else Vector3.RIGHT
	if deepest <= 0.0:
		return
	a.at += normal * deepest * 0.5
	b.at -= normal * deepest * 0.5
	var closing := (b.velocity - a.velocity).dot(normal)
	if closing > 0.0:
		a.velocity += normal * closing * 0.75
		b.velocity -= normal * closing * 0.75
		if player in [a, b] and closing > 5.0:
			shake = maxf(shake, 0.3)

static func launch(from: Vector3, to: Vector3) -> Vector3:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var distance := maxf(0.5, flat.length())
	var square := SHOT_SPEED * SHOT_SPEED
	var inside := square * square - GRAVITY * (GRAVITY * distance * distance + 2.0 * (to.y - from.y) * square)
	var angle := atan2(square - sqrt(maxf(0.0, inside)), GRAVITY * distance)
	return flat.normalized() * cos(angle) * SHOT_SPEED + Vector3.UP * sin(angle) * SHOT_SPEED

func fire(boat: Boat) -> void:
	boat.reload = Boat.RELOAD
	boat.protected = 0.0
	var ball := Ball.new()
	ball.at = boat.muzzle()
	ball.last = ball.at
	ball.velocity = launch(ball.at, boat.aim)
	ball.shooter = boat
	ball.node = MeshInstance3D.new()
	var round_shot := SphereMesh.new()
	round_shot.radius = 0.38
	round_shot.height = 0.76
	ball.node.mesh = round_shot
	ball.node.material_override = Bay.paint(Color("20262e"))
	ball.node.position = ball.at
	add_child(ball.node)
	balls.append(ball)
	var flat := Vector3(ball.velocity.x, 0, ball.velocity.z).normalized()
	boat.velocity -= flat * 1.2
	burst(ball.at + flat * 1.2, Color("f4f1ea"), 10, 2.5)
	if boat == player:
		shake = maxf(shake, 0.12)

func move_balls(delta: float) -> void:
	for ball: Ball in balls.duplicate():
		ball.last = ball.at
		ball.at += ball.velocity * delta + Vector3.DOWN * GRAVITY * delta * delta * 0.5
		ball.velocity.y -= GRAVITY * delta
		var nearest := Bay.rock_hit(ball.last, ball.at)
		var struck: Boat
		for boat in actors:
			if boat == ball.shooter or not boat.afloat():
				continue
			var point: Variant = boat.hull_hit(ball.last, ball.at)
			if point != null:
				var part := ball.last.distance_to(point) / maxf(0.001, ball.last.distance_to(ball.at))
				if part < nearest:
					nearest = part
					struck = boat
		if nearest <= 1.0:
			var point := ball.last.lerp(ball.at, nearest)
			burst(point, Color("ffb13d") if struck else Color("b98a5e"), 22, 7.0)
			if struck:
				hit(struck, ball)
		elif ball.at.y < -0.3:
			burst(Vector3(ball.at.x, 0.2, ball.at.z), Color.WHITE, 18, 6.0)
		else:
			continue
		ball.node.queue_free()
		balls.erase(ball)

func hit(boat: Boat, ball: Ball) -> void:
	if finished or boat.protected > 0.0:
		return
	boat.velocity += Vector3(ball.velocity.x, 0, ball.velocity.z).normalized() * 5.0
	boat.health -= 1
	if boat == player:
		shake = maxf(shake, 0.6)
	if ball.shooter == player:
		hud.mark_hit(boat.health <= 0)
	if boat.health <= 0:
		ball.shooter.sinks += 1
		sink(boat)

func sink(boat: Boat) -> void:
	boat.health = 0
	boat.sunk = RESPAWN
	boat.velocity = Vector3.ZERO
	burst(boat.at + Vector3.UP, Color("ff7a3d"), 40, 10.0)
	var lost := ceili(boat.gold / 2.0)
	boat.gold -= lost
	var pieces := clampi(ceili(lost / 10.0), 1, 5) if lost > 0 else 0
	for i in pieces:
		var angle := TAU * (i + rng.randf() * 0.6) / pieces
		var to := boat.at + Vector3(cos(angle), 0, sin(angle)) * rng.randf_range(4.0, 7.0)
		if not Bay.is_clear(to, 1.5):
			to = boat.at
		add_chest(to, lost / pieces + int(i < lost % pieces), boat.at)

func respawn(boat: Boat) -> void:
	var best := 0
	var safest := -1.0
	for slot in 6:
		var near := INF
		for other in actors:
			if other != boat and other.afloat():
				near = minf(near, other.at.distance_to(Bay.spawn(slot)))
		if near > safest:
			safest = near
			best = slot
	var at := Bay.spawn(best)
	boat.place(at, heading_to_centre(at))
	boat.protected = PROTECTION
	if boat == player:
		yaw = boat.yaw
		pitch = -0.14

## Without a place it floats somewhere free, away from boats and other chests.
func add_chest(to := Vector3.INF, value := CHEST_VALUE, from := Vector3.INF) -> void:
	var chest := Chest.new()
	chest.value = value
	if to == Vector3.INF:
		for attempt in 40:
			var angle := rng.randf() * TAU
			to = Vector3(cos(angle), 0, sin(angle)) * sqrt(rng.randf()) * 58.0
			var alone := chests.all(func(other: Chest): return other.at.distance_to(to) > 9.0) and actors.all(func(boat: Boat): return boat.at.distance_to(to) > 10.0)
			if alone and Bay.is_clear(to, 3.5):
				break
	chest.at = to
	chest.from = to
	if from != Vector3.INF:
		chest.from = from
		chest.flight = 0.7
	chest.node = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.6, 1.1, 1.1) * clampf(0.75 + value * 0.025, 0.8, 1.6)
	chest.node.mesh = box
	chest.node.material_override = Bay.paint(Color("ffc531"))
	add_child(chest.node)
	chests.append(chest)

func collect(delta: float) -> void:
	chest_clock += delta
	if chests.size() >= CHESTS:
		chest_clock = 0.0
	elif chest_clock >= CHEST_EVERY:
		chest_clock = 0.0
		add_chest()
	for chest: Chest in chests.duplicate():
		if chest.flight > 0.0:
			chest.flight -= delta
			continue
		var taker: Boat
		var closest := GRAB
		for boat in actors:
			if not boat.afloat():
				continue
			for spot: Vector3 in boat.spots():
				if spot.distance_to(chest.at) < closest:
					closest = spot.distance_to(chest.at)
					taker = boat
		if taker:
			taker.gold += chest.value
			chest.node.queue_free()
			chests.erase(chest)
	if not hoard_shown and time_left <= HOARD_AT:
		hoard_shown = true
		hoard = HOARD_VALUE
		hoard_clock = 0.0
		treasure.show()
		hud.announce(tr("BIG TREASURE!"))
	if hoard <= 0:
		return
	hoard_clock += delta
	if hoard_clock < HOARD_STEP:
		return
	hoard_clock -= HOARD_STEP
	# The poorest boat is served first, so the last coins do not depend on the seat.
	var near := actors.filter(func(boat: Boat): return boat.afloat() and boat.at.length() < HOARD_RADIUS)
	near.sort_custom(func(a: Boat, b: Boat): return a.gold < b.gold)
	for boat: Boat in near:
		var share := mini(HOARD_SHARE, hoard)
		boat.gold += share
		hoard -= share
	if hoard <= 0:
		treasure.hide()

func finish() -> void:
	finished = true
	firing = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	round_ended.emit()
	hud.show_result(Championship.place_of(match_report(), player.slot))

func match_report() -> Array:
	return actors.map(func(boat: Boat): return {"slot": boat.slot, "order": [boat.gold, boat.sinks], "value": boat.gold, "share": 1.0 if boat.gold > 0 else 0.0})

func leader() -> Boat:
	var best: Boat
	for boat in actors:
		if boat.gold > 0 and (best == null or boat.gold > best.gold):
			best = boat
	return best

func look() -> Vector3:
	return -Basis.from_euler(Vector3(pitch, yaw, 0)).z

func eye(at: Vector3) -> Vector3:
	var pivot := at + Vector3.UP * 4.0
	var back := pivot - look() * 10.0
	# Higher over the shore, which would cover the boat.
	back.y = maxf(back.y, lerpf(1.4, 4.2, smoothstep(Bay.RADIUS - 4.0, Bay.RADIUS + 1.0, Vector2(back.x, back.z).length())))
	var part := Bay.rock_hit(pivot, back)
	return pivot.lerp(back, clampf(part - 0.06, 0.15, 1.0)) if part < 1.0 else back

## What the middle of the screen points at: a boat, a rock or the water.
func look_target(boat: Boat, from: Vector3, direction: Vector3) -> Vector3:
	var to := from + direction * (REACH + 10.0)
	if direction.y < -0.001:
		to = from + direction * minf(REACH + 10.0, from.y / -direction.y)
	var part := Bay.rock_hit(from, to)
	var point := from.lerp(to, part) if part <= 1.0 else to
	for other in actors:
		if other == boat or not other.afloat():
			continue
		var touched: Variant = other.hull_hit(from, point)
		if touched != null:
			point = touched
	point.y = clampf(point.y, 0.0, 6.0)
	return point

func burst(at: Vector3, color: Color, amount: int, speed: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var drops := CPUParticles3D.new()
	drops.emitting = false
	drops.one_shot = true
	drops.explosiveness = 1.0
	drops.amount = amount
	drops.lifetime = 0.7
	drops.direction = Vector3.UP
	drops.spread = 55.0
	drops.initial_velocity_min = speed * 0.4
	drops.initial_velocity_max = speed
	drops.gravity = Vector3.DOWN * 12.0
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.3
	bit.material = Bay.paint(color)
	drops.mesh = bit
	drops.position = at
	add_child(drops)
	drops.finished.connect(drops.queue_free)
	drops.emitting = true

func _process(delta: float) -> void:
	clock += delta
	bay.water.set_shader_parameter("clock", clock)
	var part := Engine.get_physics_interpolation_fraction()
	for boat in actors:
		boat.present(part, clock, delta)
		boat.tag.text = str(boat.gold)
		boat.tag.visible = boat != player and boat.afloat()
	for ball in balls:
		ball.node.position = ball.last.lerp(ball.at, part)
	for chest in chests:
		var flown := 1.0 - clampf(chest.flight / 0.7, 0.0, 1.0)
		chest.node.position = chest.from.lerp(chest.at, flown) + Vector3.UP * (Bay.height(chest.at, clock) + 0.35 + sin(flown * PI) * 3.0)
		chest.node.rotation = Vector3(sin(clock * 1.4 + chest.at.x) * 0.12, chest.at.z, 0)
	var first := leader()
	crown.visible = first != null and first.afloat()
	if first:
		crown.position = first.position + Vector3.UP * (4.9 if first != player else 3.4)
		crown.rotation.y = clock * 1.5
	camera.position = eye(player.position)
	camera.rotation = Vector3(pitch, yaw, 0)
	shake = maxf(0.0, shake - delta * 1.4)
	if shake > 0.0:
		camera.position += Vector3(sin(clock * 71.0), sin(clock * 83.0 + 1.0), 0) * shake * 0.35
