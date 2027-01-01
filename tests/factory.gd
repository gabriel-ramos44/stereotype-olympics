extends SceneTree
## Rules of the factory prototype: equal stations, orders, junk, gates, stealing and whole matches between bots.
const Arena = preload("res://scripts/prototypes/factory/arena.gd")
const Layout = preload("res://scripts/prototypes/factory/layout.gd")
const Station = preload("res://scripts/prototypes/factory/station.gd")
const SPEED := 10
var arena: Arena

func _initialize() -> void:
	# Ten times faster with the same step of 1/60 s.
	Engine.time_scale = SPEED
	Engine.physics_ticks_per_second = 60 * SPEED
	Engine.max_physics_steps_per_frame = 120
	call_deferred("run")

func open(count: int, seed_value := 7) -> void:
	arena = load("res://scenes/factory_floor.tscn").instantiate()
	arena.participant_count = count
	arena.match_seed = seed_value
	arena.set_meta("scripted", true)
	root.add_child(arena)

func close() -> void:
	root.remove_child(arena)
	arena.free()

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func until(phase: int) -> void:
	while arena.phase != phase:
		await physics_frame

func stand(worker: Node3D, at: Vector3) -> void:
	worker.reset_at(at)
	worker.active = true

func use(worker: Node3D) -> void:
	worker.press_use()
	await ticks(2)

func run() -> void:
	# Every number of players gets the same distances and a closed floor.
	for count in range(2, 7):
		open(count)
		assert(arena.stations.size() == count and arena.actors.size() == count)
		for station in arena.stations:
			assert(is_equal_approx(station.position.length(), Layout.RADII[count]))
			var next: Node3D = arena.stations[(station.slot + 1) % count]
			assert(station.position.distance_to(next.position) > Layout.WIDTH + 1.5, "Stations do not touch")
			assert(station.orders == next.orders and station.parts.map(func(part): return part.kind) == next.parts.map(func(part): return part.kind), "Same orders and parts")
			var seen: Vector2 = arena.camera.unproject_position(station.to_global(Vector3(0, 0, 2)))
			assert(Rect2(Vector2.ZERO, root.get_visible_rect().size).has_point(seen), "The whole floor is on the screen")
		close()
	# Few players get boxes without an owner, equally far from the nearest stations.
	for count in [2, 3]:
		open(count)
		arena.bots.clear()
		await until(Arena.Phase.OPEN)
		assert(arena.boxes.size() == 3 and arena.boxes.all(func(item): return item.home < 0))
		if count == 2:
			var middle: Vector3 = arena.boxes[1].at
			assert(is_equal_approx(middle.distance_to(arena.stations[0].position), middle.distance_to(arena.stations[1].position)))
			stand(arena.player, middle + Vector3(0, 0.02, 1))
			await ticks(30)
			await use(arena.player)
			assert(arena.player.box and arena.boxes.size() == 2)
		await until(Arena.Phase.RESET)
		assert(arena.boxes.is_empty() and arena.stations.all(func(station): return station.pile == 0), "Spares do not go to any pile")
		close()
		await ticks(2)
	open(3)
	arena.spare_boxes = 0
	arena.bots.clear()
	await until(Arena.Phase.CLOSED)
	var a := arena.actors[0]
	var b := arena.actors[1]
	var home := arena.stations[0]
	# A filled order makes one box. A wrong part jams the machine.
	stand(a, home.to_global(Vector3(0, 0.02, -0.15)))
	var order: Array = home.orders[0].duplicate()
	for kind: int in order:
		a.hold_part(kind)
		await use(a)
	assert(home.pile == 1 and home.order == 1 and a.part < 0)
	a.hold_part(range(5).filter(func(kind): return not home.needs(kind))[0])
	await use(a)
	assert(home.jammed and home.pile == 1)
	a.use_held = true
	await ticks(64)
	a.use_held = false
	assert(not home.jammed and home.shield > 3.0)
	# Taking from the belt, and junk over the fence. A cleared machine is safe for a while.
	stand(a, home.to_global(Vector3(0, 0.02, 0.8)))
	await use(a)
	assert(a.part >= 0)
	a.aim = 1
	a.press_hit()
	await ticks(50)
	assert(arena.stations[1].jammed and a.hits == 1 and a.part < 0)
	b.hold_part(0)
	b.aim = 0
	b.press_hit()
	await ticks(50)
	assert(not home.jammed, "Protected after clearing")
	# The gate holds until the phase ends.
	a.steer = -home.global_basis.z
	stand(a, home.to_global(Vector3(1.5, 0.02, -1.0)))
	await ticks(60)
	assert(home.to_local(a.position).z > -2.0)
	home.set_pile(4)
	await until(Arena.Phase.OPEN)
	assert(not arena.stations[1].jammed)
	await ticks(60)
	assert(home.to_local(a.position).z < -2.5)
	a.steer = Vector3.ZERO
	# Loading, and a push that drops the box for anyone.
	stand(a, home.to_global(Station.PILE + Vector3(0, 0.02, -1.1)))
	await use(a)
	assert(a.boxes.size() == 1 and home.pile == 3)
	await use(a)
	assert(a.boxes.size() == 2 and home.pile == 2, "Boxes stack in the hands")
	stand(a, home.global_basis.z * 2.4)
	await use(a)
	assert(not a.box and a.score == 2 and arena.loaded.size() == 2 and a.stolen == 0)
	stand(b, home.to_global(Station.PILE + Vector3(0, 0.02, -1.1)))
	await use(b)
	assert(b.box and home.pile == 1, "Any pile can be taken")
	await use(b)
	assert(b.boxes.size() == 2 and home.pile == 0)
	stand(b, Vector3(0, 0.02, 3.6))
	stand(a, Vector3(0, 0.02, 4.6))
	a.view_yaw = 0.0
	await ticks(3)
	a.press_hit()
	await ticks(14)
	assert(not b.box and arena.boxes.size() == 2, "A push drops the whole stack")
	await ticks(90)
	stand(a, arena.boxes[0].at + Vector3(0.6, 0.02, 0))
	await use(a)
	assert(a.box and arena.boxes.size() == 1)
	# What was not loaded returns to the pile it came from, in hands or on the floor.
	var total: int = arena.stations.reduce(func(sum, station): return sum + station.pile, 0)
	await until(Arena.Phase.RESET)
	assert(arena.stations.reduce(func(sum, station): return sum + station.pile, 0) == total + 2 and home.pile == 2)
	await until(Arena.Phase.CLOSED)
	assert(arena.round_index == 1 and home.to_local(a.position).length() < 0.6)
	arena.build(5)
	assert(arena.actors.size() == 5 and arena.round_index == 0 and arena.actors.all(func(worker): return worker.score == 0))
	close()
	await ticks(2)
	# One worker alone: how much fits in a phase without anyone in the way.
	open(2)
	arena.bots.clear()
	arena.bots.append(Arena.Bot.new(arena, arena.player, 5))
	arena.bots[0].slack = 0.7
	arena.stations[0].set_pile(12)
	await until(Arena.Phase.RESET)
	print("ALONE made=", arena.stations[0].made, " loaded=", arena.player.score)
	close()
	await ticks(2)
	# Whole matches with bots only.
	for count: int in [2, 4, 6]:
		open(count, 20 + count)
		arena.bots.append(Arena.Bot.new(arena, arena.player, count))
		var counts := {"pushed": 0, "still": 0.0, "left": []}
		for worker in arena.actors:
			worker.pushed.connect(func(_source): counts.pushed += 1)
		var last := Arena.Phase.COUNTDOWN
		while not arena.finished:
			await physics_frame
			for worker in arena.actors:
				if arena.phase == Arena.Phase.OPEN and worker.velocity.length() < 0.2:
					counts.still += 1.0 / 60.0
				assert(worker.position.length() < 11.5 and worker.position.y > -0.5, "Nobody leaves the floor")
			if arena.phase != last:
				last = arena.phase
				if last == Arena.Phase.RESET:
					counts.left.append(arena.stations.reduce(func(sum, station): return sum + station.pile, 0))
		print("MATCH players=", count, " points=", arena.actors.map(func(worker): return worker.score), " made=", arena.stations.map(func(station): return station.made), " jams=", arena.actors.map(func(worker): return worker.hits), " pushes=", counts.pushed, " stolen=", arena.actors.map(func(worker): return worker.stolen), " left=", counts.left, " still=%.0f%%" % (100.0 * counts.still / (count * 8 * 15)))
		assert(arena.actors.all(func(worker): return worker.score > 0) and arena.match_report().size() == count)
		assert(counts.pushed > 0 and arena.actors.any(func(worker): return worker.stolen + worker.found > 0))
		close()
		await ticks(2)
	print("TEST_RESULT: PASS")
	quit()
