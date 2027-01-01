extends SceneTree
## Rules of the pirate prototype: the bay of each size, driving, shots, gold, sinking and whole matches between bots.
const Arena = preload("res://scripts/prototypes/pirates/arena.gd")
const Boat = preload("res://scripts/prototypes/pirates/boat.gd")
const Bay = preload("res://scripts/prototypes/pirates/bay.gd")
const STEP := 1.0 / 60.0
var arena: Arena

func _initialize() -> void:
	call_deferred("run")

func open(count := 6) -> void:
	arena = load("res://scenes/pirate_bay.tscn").instantiate()
	arena.match_seed = 7
	arena.participant_count = count
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.countdown_left = 0.0
	arena.bots.clear()

func close() -> void:
	root.remove_child(arena)
	arena.free()

func steps(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		arena.step(STEP)

func clear_chests() -> void:
	for chest in arena.chests:
		chest.node.free()
	arena.chests.clear()

func shoot(from: Boat, to: Boat) -> void:
	from.reload = 0.0
	from.aim = to.at + Vector3.UP * 0.6
	from.trigger = true
	arena.step(STEP)
	from.trigger = false
	steps(1.0)

## Distances from a start to everything that matters, in order.
func seen_from(bay: Bay, slot: int) -> Array:
	var list := bay.rocks.map(func(rock): return rock.at.distance_to(bay.spawn(slot)))
	for other in bay.count:
		list.append(bay.spawn(other).distance_to(bay.spawn(slot)))
		list.append((bay.spawn(other) * 0.66).distance_to(bay.spawn(slot)))
	list.sort()
	return list

func check_bays() -> void:
	var smaller := 0.0
	for count in range(2, 7):
		var bay := Bay.new(count)
		assert(bay.radius > smaller, "More players get more room")
		smaller = bay.radius
		assert(bay.is_clear(Vector3.ZERO, Arena.HOARD_RADIUS + 1.0), "The big treasure has room")
		var first := seen_from(bay, 0)
		for slot in count:
			assert(bay.is_clear(bay.spawn(slot), 5.0), "Starts are open water")
			var mine := seen_from(bay, slot)
			for i in first.size():
				assert(absf(mine[i] - first[i]) < 0.01, "Every start sees the same bay")
		# What is drawn follows the circles that stop boats and shots.
		var map: Node = load("res://assets/environment/pirate_bay/bay_%d.scn" % count).instantiate()
		var drawn := 0
		for node in map.get_children():
			if not String(node.name).begins_with("rock_"):
				continue
			var size := int(String(node.name).get_slice("_", 1)) / 10.0
			var buffer: PackedFloat32Array = node.multimesh.buffer
			for i in node.multimesh.instance_count:
				var at := Vector3(buffer[i * 12 + 3], 0, buffer[i * 12 + 11])
				assert(bay.rocks.any(func(rock): return rock.at.distance_to(at) < 0.01 and is_equal_approx(rock.radius, size)))
				drawn += 1
			var widest := 0.0
			for point: Vector3 in node.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if point.y > 0.0:
					widest = maxf(widest, Vector2(point.x, point.z).length())
			assert(widest > size * 0.93 and widest < size * 1.08, "Rocks look as large as they are")
		assert(drawn == bay.rocks.size())
		map.free()

func run() -> void:
	check_bays()
	open()
	var a := arena.actors[0]
	var b := arena.actors[1]
	assert(arena.chests.size() == 6 + Arena.SPARE_CHESTS)
	# Driving: it speeds up, slides in turns and stays inside the bay.
	a.throttle = 1.0
	steps(1.6)
	assert(a.velocity.length() > 14.0)
	a.steer = 1.0
	steps(0.5)
	assert(absf(a.velocity.normalized().dot(a.forward())) < 0.97, "It drifts")
	a.steer = 0.0
	steps(12.0)
	for spot in a.spots():
		assert(spot.length() < arena.bay.radius and arena.bay.is_clear(spot, 0.0))
	a.throttle = 0.0
	# Shots land where they are aimed, near and far.
	for distance: float in [8.0, 30.0, 70.0]:
		var from := Vector3(0, 1.45, 0)
		var to := Vector3(distance, 0.6, 0)
		var speed := Arena.launch(from, to)
		var time := distance / speed.x
		assert(absf(from.y + speed.y * time - 0.5 * Arena.GRAVITY * time * time - to.y) < 0.05)
	# The reload limits how often it fires.
	a.place(Vector3(40, 0, -12), 0.0)
	b.place(Vector3(40, 0, 20), 0.0)
	a.aim = Vector3(60, 0, -12)
	a.trigger = true
	var fired := 0
	for i in roundi(arena.reload_time * 2.5 / STEP):
		var loaded := a.reload
		arena.step(STEP)
		fired += int(a.reload > loaded)
	a.trigger = false
	assert(fired == 3)
	# Three hits sink. Half of the gold flies towards the shooter, and nothing is lost or created.
	steps(2.0)
	clear_chests()
	a.place(Vector3(40, 0, -12), 0.0)
	b.place(Vector3(40, 0, 8), 0.0)
	a.gold = 0
	b.gold = 45
	shoot(a, b)
	assert(b.health == 2)
	shoot(a, b)
	clear_chests()
	a.reload = 0.0
	a.aim = b.at + Vector3.UP * 0.6
	a.trigger = true
	arena.step(STEP)
	a.trigger = false
	var gap := 0.0
	while b.afloat():
		gap = a.at.distance_to(b.at)
		arena.step(STEP)
	assert(b.gold == 22 and a.sinks == 1)
	var dropped := arena.chests.filter(func(chest): return chest.dropped)
	assert(dropped.reduce(func(sum, chest): return sum + chest.value, 0) == 23)
	assert(dropped.all(func(chest): return chest.at.distance_to(a.at) < gap), "Whoever sinks a boat is the closest to its gold")
	steps(Arena.RESPAWN + 0.1)
	assert(b.afloat() and b.health == 3 and b.protected > 0.0 and b.at.distance_to(a.at) > 50.0)
	b.protected = 1.0
	arena.hit(b, new_ball(a))
	assert(b.health == 3, "A boat that just returned is safe")
	# A rock stops a shot.
	var rock: Dictionary = arena.bay.rocks[0]
	a.place(rock.at + Vector3(0, 0, 12), 0.0)
	b.place(rock.at - Vector3(0, 0, 12), 0.0)
	b.protected = 0.0
	shoot(a, b)
	assert(b.health == 3)
	# The big treasure pays everyone in the ring, is solid while it lasts and runs out.
	clear_chests()
	arena.chest_clock = 0.0
	var rocks := arena.bay.rocks.size()
	arena.time_left = Arena.HOARD_AT
	a.place(Vector3(5.5, 0, 0), 0.0)
	b.place(Vector3(-5.5, 0, 0), 0.0)
	a.gold = 0
	b.gold = 0
	steps(1.05)
	assert(a.gold == arena.hoard_share * 2 and b.gold == a.gold)
	assert(arena.hoard == arena.hoard_each * 6 - a.gold - b.gold and arena.bay.rocks.size() == rocks + 1)
	assert(arena.bay.rock_hit(Vector3(6, 1, 0), Vector3(-6, 1, 0)) < 1.0, "The treasure is cover")
	steps(16.0)
	assert(arena.hoard == 0 and a.gold + b.gold >= arena.hoard_each * 6 and arena.bay.rocks.size() == rocks)
	arena.time_left = 0.01
	arena.step(STEP)
	assert(arena.finished and arena.match_report().size() == 6)
	arena.start()
	assert(not arena.finished and arena.actors.all(func(boat): return boat.gold == 0) and arena.chests.size() == 6 + Arena.SPARE_CHESTS)
	# Number keys change how many play.
	for key: Key in [KEY_3, KEY_2, KEY_6]:
		var press := InputEventKey.new()
		press.physical_keycode = key
		press.pressed = true
		arena._unhandled_input(press)
		assert(arena.actors.size() == key - KEY_0 and arena.match_report().size() == key - KEY_0 and arena.bay.count == key - KEY_0)
	close()
	# Whole matches with bots only.
	for match_seed in [22, 44, 66, 29]:
		var count: int = {22: 2, 44: 4}.get(match_seed, 6)
		open(count)
		arena.match_seed = match_seed
		arena.start()
		arena.countdown_left = 0.0
		arena.bots.append(arena.Bot.new(arena, arena.player, 5))
		var still := 0.0
		var deepest := 0.0
		while not arena.finished:
			arena.step(STEP)
			for boat in arena.actors:
				if boat.afloat() and boat.velocity.length() < 1.0:
					still += STEP
				for spot in boat.spots():
					for stone in arena.bay.rocks:
						deepest = maxf(deepest, stone.radius - spot.distance_to(stone.at))
		var sinks: int = arena.actors.reduce(func(sum: int, boat): return sum + boat.sinks, 0)
		print("MATCH n=", count, " gold=", arena.actors.map(func(boat): return boat.gold), " sinks=", arena.actors.map(func(boat): return boat.sinks), " still=%.0fs" % still, " hoard_left=", arena.hoard)
		assert(sinks >= count and arena.actors.filter(func(boat): return boat.gold > 0).size() >= count - 1)
		assert(still < 12.0 * count and deepest < 0.5)
		close()
	print("TEST_RESULT: PASS")
	quit()

func new_ball(shooter: Boat) -> Arena.Ball:
	var ball := Arena.Ball.new()
	ball.velocity = Vector3.RIGHT
	ball.shooter = shooter
	return ball
