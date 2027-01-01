extends SceneTree
## Rules of the pirate prototype: driving, shots, gold, sinking and a whole match between bots.
const Arena = preload("res://scripts/prototypes/pirates/arena.gd")
const Boat = preload("res://scripts/prototypes/pirates/boat.gd")
const Bay = preload("res://scripts/prototypes/pirates/bay.gd")
const STEP := 1.0 / 60.0
var arena: Arena

func _initialize() -> void:
	call_deferred("run")

func open(bots := false) -> void:
	arena = load("res://scenes/pirate_bay.tscn").instantiate()
	arena.match_seed = 7
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.countdown_left = 0.0
	if not bots:
		arena.bots.clear()

func close() -> void:
	root.remove_child(arena)
	arena.free()

func steps(seconds: float) -> void:
	for i in roundi(seconds / STEP):
		arena.step(STEP)

func floating() -> int:
	return arena.chests.reduce(func(sum: int, chest): return sum + chest.value, 0)

func shoot(from: Boat, to: Boat) -> void:
	from.reload = 0.0
	from.aim = to.at + Vector3.UP * 0.6
	from.trigger = true
	arena.step(STEP)
	from.trigger = false
	steps(1.0)

func run() -> void:
	open()
	for slot in 6:
		assert(Bay.is_clear(Bay.spawn(slot), 5.0), "Spawns are open water")
	assert(Bay.is_clear(Vector3.ZERO, Arena.HOARD_RADIUS), "The big treasure has room")
	var a := arena.actors[0]
	var b := arena.actors[1]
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
		assert(spot.length() < Bay.RADIUS and Bay.is_clear(spot, 0.0))
	a.throttle = 0.0
	# Shots land where they are aimed, near and far.
	for distance: float in [8.0, 30.0, 70.0]:
		var from := Vector3(0, 1.45, 0)
		var to := Vector3(distance, 0.6, 0)
		var speed := Arena.launch(from, to)
		var time := distance / speed.x
		assert(absf(from.y + speed.y * time - 0.5 * Arena.GRAVITY * time * time - to.y) < 0.05)
	# Three hits sink. Half of the gold floats, and nothing is lost or created.
	for chest in arena.chests:
		chest.node.free()
	arena.chests.clear()
	a.place(Vector3(40, 0, -12), 0.0)
	b.place(Vector3(40, 0, 8), 0.0)
	a.gold = 0
	b.gold = 45
	shoot(a, b)
	assert(b.health == 2)
	shoot(a, b)
	var before := b.gold
	b.trigger = false
	a.reload = 0.0
	a.aim = b.at + Vector3.UP * 0.6
	a.trigger = true
	arena.step(STEP)
	a.trigger = false
	while b.afloat():
		arena.step(STEP)
	assert(b.gold == before / 2 and a.sinks == 1)
	assert(arena.chests.filter(func(chest): return chest.flight > 0.0).reduce(func(sum, chest): return sum + chest.value, 0) == before - b.gold)
	steps(Arena.RESPAWN + 0.1)
	assert(b.afloat() and b.health == 3 and b.protected > 0.0 and b.at.length() > 40.0)
	b.protected = 1.0
	arena.hit(b, new_ball(a))
	assert(b.health == 3, "A boat that just returned is safe")
	# A rock stops a shot.
	a.place(Vector3(24.2, 0, -26), 0.0)
	b.place(Vector3(24.2, 0, 0), 0.0)
	b.protected = 0.0
	shoot(a, b)
	assert(b.health == 3)
	# The big treasure pays everyone in the ring and runs out.
	arena.time_left = Arena.HOARD_AT
	a.place(Vector3(4, 0, 0), 0.0)
	b.place(Vector3(-4, 0, 0), 0.0)
	a.gold = 0
	b.gold = 0
	steps(1.05)
	assert(arena.hoard > 0 and a.gold == 4 and b.gold == 4)
	steps(8.0)
	assert(arena.hoard == 0 and a.gold + b.gold >= Arena.HOARD_VALUE)
	arena.time_left = 0.01
	arena.step(STEP)
	assert(arena.finished and arena.match_report().size() == 6)
	arena.start()
	assert(not arena.finished and arena.actors.all(func(boat): return boat.gold == 0) and arena.chests.size() == Arena.CHESTS)
	close()
	# Whole matches with bots only.
	for seed_value in [3, 11, 29]:
		open()
		arena.match_seed = seed_value
		arena.start()
		arena.countdown_left = 0.0
		arena.bots.append(arena.Bot.new(arena, arena.player, seed_value))
		var still := 0.0
		var fired := 0
		var deepest := 0.0
		while not arena.finished:
			var count := arena.balls.size()
			arena.step(STEP)
			fired += maxi(0, arena.balls.size() - count)
			for boat in arena.actors:
				if boat.afloat() and boat.velocity.length() < 1.0:
					still += STEP
				for spot in boat.spots():
					for rock in Bay.ROCKS:
						deepest = maxf(deepest, rock.radius - spot.distance_to(rock.at))
		var sinks: int = arena.actors.reduce(func(sum: int, boat): return sum + boat.sinks, 0)
		print("MATCH gold=", arena.actors.map(func(boat): return boat.gold), " sinks=", arena.actors.map(func(boat): return boat.sinks), " shots=", fired, " still=%.0fs" % still, " hoard_left=", arena.hoard)
		assert(sinks >= 4 and arena.actors.filter(func(boat): return boat.gold > 0).size() >= 4)
		assert(still < 90.0 and deepest < 0.5)
		close()
	print("TEST_RESULT: PASS")
	quit()

func new_ball(shooter: Boat) -> Arena.Ball:
	var ball := Arena.Ball.new()
	ball.velocity = Vector3.RIGHT
	ball.shooter = shooter
	return ball
