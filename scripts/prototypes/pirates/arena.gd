extends Node3D
## Gold fight between motorboats. Whoever ends with the most gold wins; a sunk boat drops half and returns.
const Bay = preload("res://scripts/prototypes/pirates/bay.gd")
const Boat = preload("res://scripts/prototypes/pirates/boat.gd")
const Bot = preload("res://scripts/prototypes/pirates/bot.gd")
const Scenery = preload("res://scripts/prototypes/pirates/scenery.gd")
const Effects = preload("res://scripts/prototypes/pirates/effects.gd")
const Championship = preload("res://scripts/multiplayer/championship.gd")
const COLORS = preload("res://scripts/minigames/japan_subway/subway_ticket.gd").RINGS
const Settings = preload("res://scripts/settings.gd")
const SHOT_SPEED := 58.0
const GRAVITY := 18.0
const REACH := 80.0
const RESPAWN := 3.0
const PROTECTION := 2.0
const CHEST_VALUE := 10
## Floating chests beyond one per player, not counting what sunk boats dropped.
const SPARE_CHESTS := 2
const GRAB := 2.7
## Angle covered by the gold of a sunk boat.
const DROP_SPREAD := 2.0
## The large treasure pays every boat inside its ring until it runs out.
const HOARD_AT := 60.0
const HOARD_RADIUS := 9.0
const HOARD_STEP := 0.5
## Solid part of the treasure. It rises during the first second, pushing boats aside.
const HOARD_BODY := 2.3
const HOARD_HEIGHT := 2.6
const MOUSE := 0.0022
signal round_ended

@export_range(2, 6) var participant_count := 6
@export_range(10, 600) var round_duration := 180
@export var match_seed := 0
## Seconds for a new chest with one player. More players share the wait.
@export var chest_every := 18.0
## Gold in the big treasure for each player, and what a boat takes from it every half second.
@export var hoard_each := 30
@export var hoard_share := 3
## How far towards whoever sank it the gold of a boat flies, as a part of the distance.
@export var drop_reach := 0.85
## Seconds between two shots of the same boat.
@export var reload_time := 1.5
var actors: Array[Boat] = []
var player: Boat
var bots: Array[Bot] = []
var balls: Array[Ball] = []
var chests: Array[Chest] = []
var hoard := 0
var hoard_shown := false
var hoard_rock := {}
var hoard_clock := 0.0
var chest_clock := 0.0
var countdown_left := 0.0
var time_left := 0.0
var elapsed := 0.0
var finished := false
var rng := RandomNumberGenerator.new()
var bay: Bay
var scenery := Scenery.new()
var effects := Effects.new()
var camera := Camera3D.new()
var yaw := 0.0
var pitch := -0.14
var shake := 0.0
## How far back the camera is, from 0 to 1. It comes in at once and leaves slowly.
var boom := 1.0
var clock := 0.0
var firing := false
var crown := MeshInstance3D.new()
var treasure := Node3D.new()
var heap := MeshInstance3D.new()
var round_shot := SphereMesh.new()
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
	var dropped := false
	var node: MeshInstance3D

func _ready() -> void:
	add_child(scenery)
	add_child(effects)
	effects.setup(scenery.foam)
	round_shot.radius = 0.38
	round_shot.height = 0.76
	round_shot.radial_segments = 16
	round_shot.rings = 8
	round_shot.material = Scenery.paint(Color("20262e"))
	crown.mesh = preload("res://assets/environment/pirate_bay/crown.res")
	crown.material_override = Scenery.prop_material()
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crown)
	build_treasure()
	camera.fov = 72
	camera.far = 400
	add_child(camera)
	camera.make_current()
	hud = preload("res://scripts/prototypes/pirates/pirate_hud.gd").new()
	hud.arena = self
	add_child(hud)
	preload("res://scripts/ui/practice_pause.gd").attach(self, start, func(): return not finished, tr("WASD: steer the boat\nMouse: aim · Left click: fire\n2 to 6: number of players · R: restart · Esc: pause")).opened.connect(func(): firing = false)
	build(participant_count)

## The bay depends on how many play, so another number rebuilds it.
func build(count: int) -> void:
	participant_count = clampi(count, 2, 6)
	for boat in actors:
		remove_child(boat)
		boat.queue_free()
	actors.clear()
	bay = Bay.new(participant_count)
	scenery.build(bay)
	for slot in participant_count:
		var boat := Boat.new()
		add_child(boat)
		boat.setup(slot, COLORS[slot], bay, scenery.foam)
		actors.append(boat)
	player = actors[clampi(int(get_meta("local_slot", 0)), 0, participant_count - 1)]
	player.tag.hide()
	start()

func build_treasure() -> void:
	var deck := MeshInstance3D.new()
	deck.mesh = preload("res://assets/environment/pirate_bay/treasure_base.res")
	deck.material_override = Scenery.prop_material()
	treasure.add_child(deck)
	heap.mesh = preload("res://assets/environment/pirate_bay/treasure_gold.res")
	heap.material_override = Scenery.prop_material()
	heap.position.y = 0.2
	treasure.add_child(heap)
	var wall := CylinderMesh.new()
	wall.top_radius = HOARD_RADIUS
	wall.bottom_radius = HOARD_RADIUS
	wall.height = 1.5
	wall.radial_segments = 64
	wall.rings = 0
	wall.cap_top = false
	wall.cap_bottom = false
	wall.material = ShaderMaterial.new()
	wall.material.shader = preload("res://scripts/prototypes/pirates/ring.gdshader")
	var curtain := MeshInstance3D.new()
	curtain.mesh = wall
	curtain.position.y = 0.55
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	treasure.add_child(curtain)
	add_child(treasure)

## The ring on the water belongs to the sea, so it follows the waves.
func show_treasure(value: bool) -> void:
	treasure.visible = value
	scenery.water.set_shader_parameter("ring", HOARD_RADIUS if value else 0.0)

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
		var at := bay.spawn(boat.slot)
		boat.place(at, heading_to_centre(at))
		boat.gold = 0
		boat.sinks = 0
		boat.protected = 0.0
		if not has_meta("online") and boat != player:
			bots.append(Bot.new(self, boat, rng.randi()))
	# The first chests wait at the same distance from everybody.
	for slot in participant_count:
		add_chest(bay.spawn(slot) * 0.66)
	for i in SPARE_CHESTS:
		add_chest()
	hoard = 0
	hoard_shown = false
	bay.rocks.erase(hoard_rock)
	show_treasure(false)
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
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_R:
			start()
		elif event.physical_keycode >= KEY_2 and event.physical_keycode <= KEY_6:
			build(event.physical_keycode - KEY_0)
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
			for rock in bay.rocks:
				push(boat, spot - rock.at, rock.radius + Boat.WIDTH)
			var reach := spot.length()
			if reach > bay.radius - Boat.WIDTH:
				bounce(boat, -spot / reach, reach - bay.radius + Boat.WIDTH)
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
	boat.reload = reload_time
	boat.protected = 0.0
	var ball := Ball.new()
	ball.at = boat.muzzle()
	ball.last = ball.at
	ball.velocity = launch(ball.at, boat.aim)
	ball.shooter = boat
	ball.node = MeshInstance3D.new()
	ball.node.mesh = round_shot
	ball.node.position = ball.at
	add_child(ball.node)
	balls.append(ball)
	var flat := Vector3(ball.velocity.x, 0, ball.velocity.z).normalized()
	boat.velocity -= flat * 1.2
	boat.recoil = 0.5
	effects.muzzle(ball.at + flat * 1.2, ball.velocity.normalized())
	if boat == player:
		shake = maxf(shake, 0.12)

func move_balls(delta: float) -> void:
	for ball: Ball in balls.duplicate():
		ball.last = ball.at
		ball.at += ball.velocity * delta + Vector3.DOWN * GRAVITY * delta * delta * 0.5
		ball.velocity.y -= GRAVITY * delta
		var nearest := bay.rock_hit(ball.last, ball.at)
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
			effects.impact(point, struck != null)
			if struck:
				hit(struck, ball)
		elif ball.at.y < -0.3:
			effects.splash(Vector3(ball.at.x, 0, ball.at.z))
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
		hud.mark_hurt(ball.shooter.at)
	if ball.shooter == player:
		hud.mark_hit(boat.health <= 0)
	if boat.health <= 0:
		ball.shooter.sinks += 1
		sink(boat, ball.shooter)

func sink(boat: Boat, by: Boat) -> void:
	boat.health = 0
	boat.sunk = RESPAWN
	boat.velocity = Vector3.ZERO
	effects.wreck(boat.at)
	var lost := ceili(boat.gold / 2.0)
	boat.gold -= lost
	var pieces := clampi(ceili(lost / 10.0), 1, 5) if lost > 0 else 0
	# The gold flies towards whoever sank it, who still has to fetch it.
	var towards := by.at - boat.at
	var facing := atan2(towards.z, towards.x)
	var reach := clampf(towards.length() * drop_reach, 6.0, 20.0)
	for i in pieces:
		var angle := facing + ((i + rng.randf()) / pieces - 0.5) * DROP_SPREAD
		var to := boat.at + Vector3(cos(angle), 0, sin(angle)) * reach * rng.randf_range(0.75, 1.25)
		if not bay.is_clear(to, 1.5):
			to = boat.at
		add_chest(to, lost / pieces + int(i < lost % pieces), boat.at)

## Back by the shore, at the free place farthest from everybody.
func respawn(boat: Boat) -> void:
	var at := bay.spawn(boat.slot)
	var safest := -1.0
	for i in participant_count * 3:
		var angle := TAU * i / (participant_count * 3)
		var spot := Vector3(cos(angle), 0, sin(angle)) * at.length()
		if not bay.is_clear(spot, 4.0):
			continue
		var near := INF
		for other in actors:
			if other != boat and other.afloat():
				near = minf(near, other.at.distance_to(spot))
		if near > safest:
			safest = near
			at = spot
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
			to = Vector3(cos(angle), 0, sin(angle)) * sqrt(rng.randf()) * (bay.radius - 8.0)
			var alone := chests.all(func(other: Chest): return other.at.distance_to(to) > 9.0) and actors.all(func(boat: Boat): return boat.at.distance_to(to) > 10.0)
			if alone and bay.is_clear(to, 3.5):
				break
	chest.at = to
	chest.from = to
	if from != Vector3.INF:
		chest.from = from
		chest.flight = 0.7
		chest.dropped = true
	chest.node = MeshInstance3D.new()
	chest.node.mesh = preload("res://assets/environment/pirate_bay/chest.res")
	chest.node.material_override = Scenery.prop_material()
	chest.node.scale = Vector3.ONE * clampf(1.05 + value * 0.018, 1.15, 1.8)
	add_child(chest.node)
	chests.append(chest)

func collect(delta: float) -> void:
	chest_clock += delta
	if chests.filter(func(chest: Chest): return not chest.dropped).size() >= participant_count + SPARE_CHESTS:
		chest_clock = 0.0
	elif chest_clock >= chest_every / participant_count:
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
			effects.sparkle(chest.at)
			chest.node.queue_free()
			chests.erase(chest)
	if not hoard_shown and time_left <= HOARD_AT:
		hoard_shown = true
		hoard = hoard_each * participant_count
		hoard_clock = 0.0
		hoard_rock = {"at": Vector3.ZERO, "radius": 0.1, "height": HOARD_HEIGHT}
		bay.rocks.append(hoard_rock)
		show_treasure(true)
		hud.announce(tr("BIG TREASURE!"))
	if hoard <= 0:
		return
	hoard_rock.radius = minf(HOARD_BODY, hoard_rock.radius + HOARD_BODY * delta)
	hoard_clock += delta
	if hoard_clock < HOARD_STEP:
		return
	hoard_clock -= HOARD_STEP
	# The poorest boat is served first, so the last coins do not depend on the seat.
	var near := actors.filter(func(boat: Boat): return boat.afloat() and boat.at.length() < HOARD_RADIUS)
	near.sort_custom(func(a: Boat, b: Boat): return a.gold < b.gold)
	for boat: Boat in near:
		var share := mini(hoard_share, hoard)
		boat.gold += share
		hoard -= share
	if hoard <= 0:
		bay.rocks.erase(hoard_rock)
		show_treasure(false)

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

## Part of the way behind the boat before the first rock.
func free_view(at: Vector3) -> float:
	var pivot := at + Vector3.UP * 4.0
	return minf(1.06, bay.rock_hit(pivot, pivot - look() * 10.0))

func eye(at: Vector3) -> Vector3:
	var pivot := at + Vector3.UP * 4.0
	var back := pivot - look() * 10.0
	# Higher over the shore, which would cover the boat.
	back.y = maxf(back.y, lerpf(1.4, 4.2, smoothstep(bay.radius - 4.0, bay.radius + 1.0, Vector2(back.x, back.z).length())))
	var part := free_view(at)
	# With a rock behind, it comes closer and lower, so the boat stays in view.
	part = minf(boom, clampf(part - 0.06, 0.15, 1.0))
	return pivot.lerp(back, part) + Vector3.DOWN * (1.0 - part) * 0.9

## What the middle of the screen points at: a boat, a rock or the water.
func look_target(boat: Boat, from: Vector3, direction: Vector3) -> Vector3:
	var to := from + direction * (REACH + 10.0)
	# At the height of a hull, so a shot ahead of a distant boat does not fly over it.
	if direction.y < -0.001:
		to = from + direction * minf(REACH + 10.0, (from.y - 0.8) / -direction.y)
	var part := bay.rock_hit(from, to)
	var point := from.lerp(to, part) if part <= 1.0 else to
	for other in actors:
		if other == boat or not other.afloat():
			continue
		var touched: Variant = other.hull_hit(from, point)
		if touched != null:
			point = touched
	point.y = clampf(point.y, 0.0, 6.0)
	return point

func _process(delta: float) -> void:
	clock += delta
	scenery.set_clock(clock)
	var part := Engine.get_physics_interpolation_fraction()
	for boat in actors:
		boat.present(part, clock, delta)
		boat.tag.text = str(boat.gold)
		boat.tag.visible = boat != player and boat.afloat()
		# Small beside the camera, still readable across the bay.
		boat.tag.scale = Vector3.ONE * clampf(camera.position.distance_to(boat.position) * 0.036, 0.5, 2.2)
	for ball in balls:
		ball.node.position = ball.last.lerp(ball.at, part)
	for chest in chests:
		var flown := 1.0 - clampf(chest.flight / 0.7, 0.0, 1.0)
		chest.node.position = chest.from.lerp(chest.at, flown) + Vector3.UP * (bay.height(chest.at, clock) + 0.3 + sin(flown * PI) * 3.0)
		chest.node.rotation = Vector3(sin(clock * 1.4 + chest.at.x) * 0.12, chest.at.z, 0)
	if treasure.visible:
		var risen: float = hoard_rock.get("radius", HOARD_BODY) / HOARD_BODY
		treasure.position.y = bay.height(Vector3.ZERO, clock) * 0.5 - 2.6 * (1.0 - risen)
		heap.scale.y = lerpf(0.25, 1.0, float(hoard) / (hoard_each * participant_count))
	var first := leader()
	# The local player has it in the HUD, where it does not cover what is ahead.
	crown.visible = first != null and first.afloat() and (first != player or finished)
	if first:
		crown.position = first.position + Vector3.UP * (4.9 if first != player else 3.4)
		crown.rotation.y = clock * 1.5
	boom = minf(1.0, boom + delta * 0.9)
	camera.position = eye(player.position)
	boom = minf(boom, clampf(free_view(player.position) - 0.06, 0.15, 1.0))
	camera.rotation = Vector3(pitch, yaw, 0)
	shake = maxf(0.0, shake - delta * 1.4)
	if shake > 0.0:
		camera.position += Vector3(sin(clock * 71.0), sin(clock * 83.0 + 1.0), 0) * shake * 0.35
