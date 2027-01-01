extends RefCounted
## Practice opponent. It weighs chests, rivals and the big treasure by its own taste, and steers around obstacles.
const Boat = preload("res://scripts/prototypes/pirates/boat.gd")
const SIGHT := 46.0
const THINK := 0.2
const LOOK_AHEAD := 20.0
## How much each way to play likes chests, fights and the treasure, goes for the leader and fears being hit.
const STYLES := {
	"collector": {"chests": 1.6, "fights": 0.3, "treasure": 1.0, "spite": 0.0, "fear": 0.35},
	"hunter": {"chests": 0.7, "fights": 1.5, "treasure": 0.9, "spite": 1.0, "fear": 0.0},
	"fighter": {"chests": 0.6, "fights": 1.8, "treasure": 0.9, "spite": 0.0, "fear": 0.0},
	"camper": {"chests": 0.8, "fights": 0.5, "treasure": 3.0, "spite": 0.2, "fear": 0.1},
	"careful": {"chests": 1.2, "fights": 0.0, "treasure": 0.3, "spite": 0.0, "fear": 1.0},
}
var arena: Node3D
var boat: Boat
var rng := RandomNumberGenerator.new()
var style := ""
var taste: Dictionary
## Above one it misses by more.
var skill := 1.0
var goal := Vector3.ZERO
var course := Vector3.FORWARD
var target: Boat
var chasing := false
var wait := 0.0
var patience := 1.0
var error := Vector3.ZERO
var lead := 1.0
var side := 1.0
var stopped := 0.0
var backing := 0.0

func _init(match_arena: Node3D, owned: Boat, random_seed: int) -> void:
	arena = match_arena
	boat = owned
	rng.seed = random_seed
	skill = rng.randf_range(0.9, 1.5)
	side = 1.0 if rng.randf() < 0.5 else -1.0
	wait = rng.randf() * THINK
	dress(STYLES.keys()[rng.randi() % STYLES.size()])
	miss(20.0)

## "passive" stays by the shore and "harmless" collects without a shot. They only exist for comparisons.
func dress(name: String) -> void:
	style = name
	taste = STYLES.get(name, STYLES.careful if name == "passive" else STYLES.collector)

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
	var first: Boat = arena.leader()
	var closest := SIGHT
	var threat: Boat
	var threat_at := 26.0
	target = null
	for other: Boat in arena.actors:
		if other == boat or not other.afloat() or other.protected > 0.4:
			continue
		var distance := other.at.distance_to(boat.at)
		if distance < threat_at:
			threat_at = distance
			threat = other
		if distance > SIGHT:
			continue
		var pull := distance - (3 - other.health) * 5.0 - other.gold * 0.06
		if other == first:
			pull -= 24.0 * taste.spite
		if pull < closest:
			closest = pull
			target = other
	choose_goal(first)
	# The wounded and the careful leave a fight, sliding around instead of into the shore.
	if threat and not chasing and rng.randf() < taste.fear * (1.0 if boat.health < 3 else 0.45):
		var away := (boat.at - threat.at).normalized()
		var around := Vector3(-boat.at.z, 0, boat.at.x).normalized()
		if around.dot(away) < 0.0:
			around = -around
		goal = boat.at + (away + around * (0.4 + boat.at.length() / arena.bay.radius)).normalized() * 22.0
	if style == "passive":
		goal = boat.at.normalized() * (arena.bay.radius - 6.0)
	course = free_course((goal - boat.at).normalized())

## Everything is compared as gold per second of travel.
func choose_goal(first: Boat) -> void:
	var best := 0.0
	goal = Vector3.ZERO
	chasing = false
	for chest in arena.chests:
		# Nobody leaves the gold of a boat that just sank.
		var wish: float = maxf(1.1, taste.chests) if chest.dropped else taste.chests
		var worth: float = chest.value * wish / (chest.at.distance_to(boat.at) / 14.0 + 1.2)
		if worth > best:
			best = worth
			goal = chest.at
	for other: Boat in arena.actors:
		if other == boat or not other.afloat() or other.protected > 0.4:
			continue
		var prize: float = (6.0 + other.gold * 0.25) * (1.0 + (3 - other.health) * 0.3) * (1.0 + taste.spite * float(other == first))
		var offset := boat.at - other.at
		var worth: float = prize * taste.fights / (offset.length() / 12.0 + 4.5)
		if worth > best:
			best = worth
			chasing = true
			# It circles at a distance where both can still miss.
			goal = other.at + offset.normalized().rotated(Vector3.UP, 0.75 * side) * 17.0
	if arena.hoard > 0:
		var worth: float = 13.0 * arena.hoard_share * taste.treasure / (maxf(0.0, boat.at.length() - 7.0) / 14.0 + 2.0)
		if worth > best:
			chasing = false
			var angle: float = atan2(boat.at.z, boat.at.x) + 0.9 * side
			goal = Vector3(cos(angle), 0, sin(angle)) * arena.HOARD_RADIUS * 0.68

## The free heading closest to the wanted one.
func free_course(wanted: Vector3) -> Vector3:
	var reach := minf(LOOK_AHEAD, goal.distance_to(boat.at) + 2.0)
	for turn: float in [0.0, 0.25, -0.25, 0.5, -0.5, 0.8, -0.8, 1.15, -1.15, 1.6, -1.6, 2.2, -2.2]:
		var heading := wanted.rotated(Vector3.UP, turn * side)
		if is_open(heading, reach):
			return heading
	return -boat.at.normalized()

func is_open(heading: Vector3, reach: float) -> bool:
	for rock: Dictionary in arena.bay.rocks:
		var offset: Vector3 = rock.at - boat.at
		var along := clampf(offset.dot(heading), 0.0, reach)
		if along > 0.0 and offset.distance_to(heading * along) < rock.radius + 2.4:
			return false
	for other: Boat in arena.actors:
		if other != boat and other.afloat():
			var offset := other.at - boat.at
			var along := clampf(offset.dot(heading), 0.0, minf(reach, 10.0))
			if along > 0.0 and offset.distance_to(heading * along) < 3.2:
				return false
	return (boat.at + heading * minf(reach, 9.0)).length() < arena.bay.radius - 2.5 or heading.dot(boat.at) < 0.0

func drive(delta: float) -> void:
	if backing > 0.0:
		backing -= delta
		boat.throttle = -1.0
		boat.steer = side
		return
	var turn := boat.forward().signed_angle_to(course, Vector3.UP)
	boat.steer = clampf(-turn * 2.0, -1.0, 1.0)
	boat.throttle = 1.0 if absf(turn) < 1.1 else 0.45
	if style == "passive" and boat.at.length() > arena.bay.radius - 12.0:
		boat.throttle = 0.0
		return
	# The ring is too tight for full speed.
	if arena.hoard > 0 and not chasing and goal.length() < arena.HOARD_RADIUS and boat.at.length() < arena.HOARD_RADIUS + 3.0:
		boat.throttle = minf(boat.throttle, 0.45)
	stopped = stopped + delta if boat.velocity.length() < 1.5 else 0.0
	if stopped > 0.9:
		stopped = 0.0
		backing = 0.9
		side = -side

func miss(distance: float) -> void:
	var spread := (2.6 + distance * 0.2) * skill
	error = Vector3(rng.randf_range(-spread, spread), 0, rng.randf_range(-spread, spread))
	lead = rng.randf_range(0.75, 1.1)

func shoot(delta: float) -> void:
	if target == null or not target.afloat() or style in ["passive", "harmless"]:
		boat.aim = boat.at + boat.forward() * 30.0
		patience = maxf(patience, 0.35)
		return
	var distance := target.at.distance_to(boat.at)
	boat.aim = target.at + target.velocity * lead * distance / arena.SHOT_SPEED + error + Vector3.UP * 0.6
	if boat.reload > 0.0:
		return
	patience -= delta
	if patience <= 0.0 and arena.bay.rock_hit(boat.muzzle(), boat.aim) == INF:
		boat.trigger = true
		patience = rng.randf_range(0.3, 1.9) * skill
		miss(distance)
