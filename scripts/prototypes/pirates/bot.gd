extends RefCounted
## Practice opponent. It goes for gold, steers around rocks and shoots at whoever is near.
const Boat = preload("res://scripts/prototypes/pirates/boat.gd")
const Bay = preload("res://scripts/prototypes/pirates/bay.gd")
const SIGHT := 42.0
const THINK := 0.25
var arena: Node3D
var boat: Boat
var rng := RandomNumberGenerator.new()
var goal := Vector3.ZERO
var target: Boat
var wait := 0.0
var patience := 0.0
var error := Vector3.ZERO
var stopped := 0.0
var backing := 0.0

func _init(match_arena: Node3D, owned: Boat, random_seed: int) -> void:
	arena = match_arena
	boat = owned
	rng.seed = random_seed
	patience = rng.randf_range(1.0, 3.0)
	error = Vector3(rng.randf_range(-6.0, 6.0), 0, rng.randf_range(-6.0, 6.0))

func tick(delta: float) -> void:
	boat.trigger = false
	if not boat.afloat():
		return
	wait -= delta
	if wait <= 0.0:
		wait = THINK
		think()
	drive(delta)
	shoot(delta)

func think() -> void:
	target = null
	var closest := SIGHT
	for other: Boat in arena.actors:
		if other == boat or not other.afloat() or other.protected > 0.0:
			continue
		var distance := other.at.distance_to(boat.at) - other.gold * 0.1
		if distance < closest:
			closest = distance
			target = other
	if arena.hoard > 0:
		var angle: float = arena.elapsed * 0.35 + boat.slot * TAU / 6.0
		goal = Vector3(cos(angle), 0, sin(angle)) * arena.HOARD_RADIUS * 0.6
		return
	var best := INF
	goal = Vector3.ZERO
	for chest in arena.chests:
		var cost: float = chest.at.distance_to(boat.at) - chest.value * 0.8
		if cost < best:
			best = cost
			goal = chest.at

func drive(delta: float) -> void:
	if backing > 0.0:
		backing -= delta
		boat.throttle = -1.0
		boat.steer = 1.0 if boat.slot % 2 else -1.0
		return
	var ahead := boat.forward()
	var course := (goal - boat.at).normalized()
	for rock in Bay.ROCKS:
		var offset: Vector3 = rock.at - boat.at
		var along := offset.dot(course)
		if along < 0.0 or along > minf(20.0, goal.distance_to(boat.at) + rock.radius):
			continue
		var side := Vector3(-course.z, 0, course.x)
		var across := offset.dot(side)
		var room: float = rock.radius + 3.2
		if absf(across) < room:
			course = (course - side * (signf(across) if across != 0.0 else 1.0) * (room - absf(across)) / maxf(3.0, along) * 1.6).normalized()
	var turn := ahead.signed_angle_to(course, Vector3.UP)
	boat.steer = clampf(-turn * 1.8, -1.0, 1.0)
	boat.throttle = 1.0 if absf(turn) < 1.0 else 0.35
	stopped = stopped + delta if boat.velocity.length() < 1.5 else 0.0
	if stopped > 1.2:
		stopped = 0.0
		backing = 1.1

func shoot(delta: float) -> void:
	patience -= delta
	if target == null or not target.afloat():
		boat.aim = boat.at + boat.forward() * 30.0
		return
	var distance := target.at.distance_to(boat.at)
	boat.aim = target.at + target.velocity * distance / arena.SHOT_SPEED + error + Vector3.UP * 0.6
	if patience <= 0.0 and boat.reload <= 0.0 and Bay.rock_hit(boat.muzzle(), boat.aim) == INF:
		boat.trigger = true
		patience = rng.randf_range(1.8, 4.5)
		var spread := 2.5 + distance * 0.24
		error = Vector3(rng.randf_range(-spread, spread), 0, rng.randf_range(-spread, spread))
