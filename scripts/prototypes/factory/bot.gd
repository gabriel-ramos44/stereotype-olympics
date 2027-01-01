extends RefCounted
## Practice opponent. Fills its orders with human pauses, throws junk at the leader and carries or steals boxes.
const Layout = preload("res://scripts/prototypes/factory/layout.gd")
const Station = preload("res://scripts/prototypes/factory/station.gd")
const Worker = preload("res://scripts/prototypes/factory/worker.gd")
const MISTAKE := 0.04
var arena: Node3D
var worker: Worker
var home: Station
var rng := RandomNumberGenerator.new()
## Slower bots wait longer between actions.
var slack := 1.0
## How much a rival box is worth over an own one, in seconds of walking.
var greed := 0.0
## Smallest stack it goes for, how far it runs after a carrier, and whether it only waits at the platform.
var appetite := 1
var chase := 1.9
var ambush := false
## Seconds between throws. INF never throws.
var spite := 7.0
var wanted := 1
var wait := 0.0
var grudge := 0.0
var goal: Station.Part
## The part in the hands goes to a rival, or by mistake into the own machine.
var throwing := false
var think := 0.0
var spot := Vector3.ZERO

func _init(match_arena: Node3D, owned: Worker, random_seed: int) -> void:
	arena = match_arena
	worker = owned
	home = arena.stations[worker.slot]
	rng.seed = random_seed
	slack = rng.randf_range(0.7, 1.5)
	greed = rng.randf_range(-0.3, 0.9)
	wait = rng.randf_range(0.3, 0.9) * slack
	spite = rng.randf_range(5.0, 11.0)
	grudge = spite * rng.randf()

func pause() -> void:
	wait = rng.randf_range(0.2, 0.55) * slack

func tick(delta: float) -> void:
	worker.steer = Vector3.ZERO
	worker.use_held = false
	wait = maxf(0.0, wait - delta)
	if worker.knockdown_time > 0.0 or worker.lifting > 0.0:
		return
	if arena.phase == arena.Phase.CLOSED:
		grudge -= delta
		produce()
	else:
		think -= delta
		goal = null
		carry()

func produce() -> void:
	var here := home.to_local(worker.position)
	if home.jammed:
		walk_inside(here, Vector3(0, 0, -0.15))
		worker.use_held = home.near_machine(here) and wait <= 0.0
		return
	if worker.part >= 0:
		if throwing and arena.junk_enabled:
			if wait <= 0.0:
				worker.aim = leader()
				worker.press_hit()
				pause()
			return
		walk_inside(here, Vector3(0, 0, -0.15))
		if home.near_machine(here) and wait <= 0.0:
			worker.press_use()
			pause()
		return
	if goal == null or goal not in home.parts or goal.x < -1.7:
		choose(here)
	if goal == null:
		return
	walk_inside(here, Vector3(clampf(goal.x - 0.1, -1.8, 1.8), 0, 0.8))
	if wait <= 0.0 and arena.target_of(worker).get("part") == goal:
		worker.press_use()
		pause()

func choose(here: Vector3) -> void:
	throwing = arena.junk_enabled and grudge <= 0.0
	if throwing:
		grudge = spite * rng.randf_range(0.7, 1.3)
	var wrong := throwing or rng.randf() < MISTAKE
	goal = null
	var closest := INF
	for part in home.parts:
		if home.needs(part.kind) != wrong and part.x > -1.2 and absf(part.x - here.x) < closest:
			closest = absf(part.x - here.x)
			goal = part

func leader() -> int:
	var best := -1
	var most := -INF
	for other: Worker in arena.actors:
		if other != worker:
			var worth: float = other.score + arena.stations[other.slot].pile + rng.randf() * 3.0
			if worth > most:
				most = worth
				best = other.slot
	return best

func walk_inside(here: Vector3, to: Vector3) -> void:
	var offset := to - here
	offset.y = 0
	worker.steer = home.global_basis * (offset * 4.0).limit_length() if offset.length() > 0.06 else Vector3.ZERO

func carry() -> void:
	var kind: String = arena.target_of(worker).get("kind", "")
	if worker.box:
		if kind in ["box", "pile"] and worker.boxes.size() < wanted and trip_time(worker.position, worker.boxes.size() + 1) + 0.6 < arena.phase_left:
			press()
			return
		walk(Vector3.ZERO)
		if kind == "load":
			press()
		return
	if think <= 0.0:
		think = rng.randf_range(0.3, 0.6)
		wanted = mini(arena.carry_speeds.size(), rng.randi_range(appetite, 3))
		spot = best_box()
	if attack():
		return
	if spot != Vector3.INF:
		walk(spot)
		if arena.flat(worker.position, spot) < 0.5 and kind in ["box", "pile"]:
			press()
			think = 0.0
	elif ambush:
		walk(home.global_position.normalized() * (Layout.PLATFORM + 1.4))

func press() -> void:
	if wait <= 0.0:
		worker.press_use()
		pause()

## Runs at the closest rival with boxes.
func attack() -> bool:
	if worker.cooldown > 0.0:
		return false
	var victim: Worker
	var closest := chase
	for other: Worker in arena.actors:
		if other != worker and other.box and other.protection_time <= 0.0 and arena.flat(worker.position, other.position) < closest:
			closest = arena.flat(worker.position, other.position)
			victim = other
	if victim == null:
		return false
	walk(victim.position)
	if closest < 1.35 and wait <= 0.0:
		worker.steer = (victim.position - worker.position) * Vector3(1, 0, 1)
		worker.press_hit()
		pause()
	return true

func trip_time(from: Vector3, boxes: int) -> float:
	return maxf(0.0, arena.flat(from, Vector3.ZERO) - Layout.PLATFORM - 1.0) / arena.carry_speeds[boxes - 1]

## Cheapest trip to a box and then to the platform. Rich piles are more tempting.
func best_box() -> Vector3:
	var best := Vector3.INF
	var cost := INF
	for item in arena.boxes:
		var price: float = arena.flat(worker.position, item.at) / 5.0 + trip_time(item.at, 1)
		if price + 0.5 > arena.phase_left:
			continue
		price += crowd(item.at)
		if price < cost:
			cost = price
			best = item.at
	if ambush:
		return best if cost < 2.0 else Vector3.INF
	for station: Station in arena.stations:
		if station.pile == 0:
			continue
		var at := station.to_global(Station.PILE + Vector3(0, 0, -1.1))
		var price: float = arena.flat(worker.position, at) / 5.0 + trip_time(at, 1)
		if price + 0.5 > arena.phase_left:
			continue
		price += rng.randf() * 0.5 - mini(station.pile, 3) * 0.3 + crowd(at)
		if station != home:
			price -= greed
		if price < cost:
			cost = price
			best = at
	return best

## Seconds lost for each rival already there.
func crowd(at: Vector3) -> float:
	var near := 0
	for other: Worker in arena.actors:
		near += int(other != worker and arena.flat(other.position, at) < 2.0)
	return near * 0.7

func walk(to: Vector3) -> void:
	var here := home.to_local(worker.position)
	if here.z > -Layout.DEPTH * 0.5 - 0.1 and absf(here.x) < Layout.WIDTH * 0.5:
		# The pile takes the left side, so the way out is on the right of the machine.
		if here.z > -0.3:
			walk_inside(here, Vector3(1.5, 0, -0.5))
		else:
			walk_inside(here, Vector3(maxf(here.x, 1.2), 0, -2.7))
		return
	var from := Vector2(worker.position.x, worker.position.z)
	var end := Vector2(to.x, to.z)
	if end.length() > Layout.PLATFORM + 0.5:
		var near := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, from, end)
		if near.length() < Layout.PLATFORM + 0.45 and near != from:
			var side := near.normalized() if near.length() > 0.05 else (end - from).orthogonal().normalized()
			end = side * (Layout.PLATFORM + 1.1)
	var offset := end - from
	worker.steer = Vector3(offset.x, 0, offset.y).normalized() * minf(1.0, offset.length() * 3.0)
