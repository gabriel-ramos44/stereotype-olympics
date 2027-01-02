extends SceneTree
## Rules of the frozen lake prototype: plates, pouring, cuts, throws, pushes, the bear, points and whole matches between bots.
const Arena = preload("res://scripts/prototypes/lake/arena.gd")
const Ice = preload("res://scripts/prototypes/lake/ice.gd")
const SPEED := 10
var arena: Arena

func _initialize() -> void:
	# Ten times faster with the same step of 1/60 s.
	Engine.time_scale = SPEED
	Engine.physics_ticks_per_second = 60 * SPEED
	Engine.max_physics_steps_per_frame = 120
	call_deferred("run")

func open(count: int, seed_value := 7) -> void:
	arena = load("res://scenes/frozen_lake.tscn").instantiate()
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

func stand(skater: Node3D, at: Vector2) -> void:
	skater.reset_at(Ice.to_floor(at) + Vector3.UP * 0.02)
	skater.active = true

## A round without bots and with the bottles gone.
func quiet() -> void:
	arena.bots.clear()
	await until(Arena.Phase.PLAY)
	for item in arena.bottles:
		item.node.queue_free()
	arena.bottles.clear()
	arena.refill_time = 999.0
	arena.refill_left = 999.0

func run() -> void:
	for count in range(2, 7):
		open(count)
		var ice := arena.ice
		var open_plates := PackedByteArray()
		for plate in ice.plates:
			open_plates.append(1)
			for i in plate.near:
				assert(plate.index in ice.plates[i].near)
				var shared := Array(plate.shape).filter(func(corner): return Array(ice.plates[i].shape).any(func(other): return corner.is_equal_approx(other)))
				assert(shared.size() == 2, "Neighbours share a whole side")
			assert(ice.plate_at(plate.center) == plate)
		assert(ice.pieces(open_plates).size() == 1, "The island starts whole")
		assert(ice.doomed().count(1) == 0)
		for skater in arena.actors:
			assert(ice.supports(Ice.to_plane(skater.position)))
		var places := arena.starts()
		var apart := range(count).map(func(i): return places[i].distance_to(places[(i + 1) % count]))
		assert(apart.max() < apart.min() * 1.03, "Neighbours start equally far")
		for plate in ice.plates:
			assert(Rect2(Vector2.ZERO, root.get_visible_rect().size).has_point(arena.camera.unproject_position(Ice.to_floor(plate.center))), "The whole island is on the screen")
		print("ISLAND players=", count, " plates=", ice.plates.size())
		close()
	await ticks(2)
	# Starts and first bottles are on the ice, whatever the shape of the island.
	for count in range(2, 7):
		open(count)
		for i in 40:
			arena.begin_round()
			assert(arena.actors.all(func(skater): return arena.ice.supports(Ice.to_plane(skater.position), 0.0)))
			assert(arena.bottles.all(func(item): return arena.ice.supports(Ice.to_plane(item.at), 0.0)))
		close()
	await ticks(2)
	# Standing and walking never break the ice. Pouring wets what is below, and that melts.
	open(3)
	await quiet()
	var a := arena.actors[0]
	var b := arena.actors[1]
	var c := arena.actors[2]
	var ice := arena.ice
	var whole := ice.solid_count()
	await ticks(200)
	assert(ice.solid_count() == whole)
	stand(a, Vector2.ZERO)
	a.hold(8)
	a.pour_held = true
	await ticks(3)
	a.pour_held = false
	var below := ice.plate_at(Vector2.ZERO)
	assert(below.state == Ice.WET and below.by == 0 and a.vodka == 7)
	a.steer = Vector3(0, 0, 1)
	await ticks(40)
	a.steer = Vector3.ZERO
	assert(below.state == Ice.WET)
	await ticks(40)
	assert(below.state == Ice.HOLE and ice.solid_count() == whole - 1 and not a.fallen)
	# A broken bottle wets three plates, and one that lands in the water none.
	stand(a, Vector2(0, 3))
	a.aim = Vector3(0, 0, -2.6)
	a.press_hit()
	await ticks(45)
	assert(a.held == null and ice.plates.filter(func(plate): return plate.state == Ice.WET).size() == 3)
	await ticks(100)
	assert(ice.solid_count() == whole - 4)
	# A cut piece trembles, then sinks with who is on it.
	var corner: Ice.Plate = ice.plates[0]
	stand(b, corner.center)
	stand(a, Vector2(0, 3.4))
	stand(c, Vector2(3.4, 0))
	for i in corner.near:
		ice.wet(ice.plates[i], 0)
	assert(ice.doomed()[corner.index] == 1 and corner.state == Ice.FIRM)
	await ticks(95)
	assert(corner.state == Ice.LOOSE and not b.fallen)
	await ticks(62)
	assert(corner.state == Ice.HOLE and corner.cut and b.fallen and a.sunk == 1 and b.score == 0)
	# A push drops the bottle and sends the other over the edge.
	var edge := Vector2.DOWN
	while ice.supports(edge + Vector2(0, 0.1), 0.0):
		edge.y += 0.1
	stand(a, edge - Vector2(0, 1.5))
	stand(c, edge - Vector2(0, 0.5))
	c.hold(5)
	a.view_yaw = PI
	await ticks(3)
	a.press_hit()
	await ticks(14)
	assert(c.held == null and arena.bottles.size() == 1 and arena.bottles[0].vodka == 5)
	await ticks(60)
	assert(c.fallen and c.score == 1 and a.sunk == 2)
	assert(arena.phase == Arena.Phase.BREAK and arena.winner == a and a.score == 3 and a.wins == 1)
	await until(Arena.Phase.PLAY)
	assert(arena.round_index == 1 and arena.alive().size() == 3 and arena.ice.solid_count() == arena.ice.plates.size())
	# A jump clears one missing plate, unless it is off.
	for jumps in [true, false]:
		await quiet()
		arena.jump_enabled = jumps
		ice = arena.ice
		for i in ice.plates.size():
			var plate := ice.plates[i]
			if absf(plate.center.y) < 0.62:
				plate.state = Ice.HOLE
		stand(a, Vector2(0, 2.4))
		a.steer = Vector3(0, 0, -1)
		for i in 60:
			if not ice.supports(Ice.to_plane(a.position) + Vector2(0, -0.3), 0.05):
				a.press_jump()
			await physics_frame
		a.steer = Vector3.ZERO
		assert(a.fallen != jumps)
		arena.begin_round()
		await until(Arena.Phase.PLAY)
	close()
	await ticks(2)
	# With nobody doing anything, the bear ends the round.
	open(4)
	await quiet()
	await until(Arena.Phase.BREAK)
	assert(arena.round_clock > arena.bear_time and arena.bear_runs < 12)
	print("BEAR alone=%.1f runs=%d" % [arena.round_clock, arena.bear_runs])
	arena.build(5)
	assert(arena.actors.size() == 5 and arena.round_index == 0)
	close()
	await ticks(2)
	for count: int in [2, 4, 6]:
		open(count, 30 + count)
		arena.bots.append(Arena.Bot.new(arena, arena.player, count))
		var causes := {}
		var times := []
		arena.fell.connect(func(_skater, cause, _culprit): causes[cause] = causes.get(cause, 0) + 1)
		arena.round_ended.connect(func(_winner): times.append(snappedf(arena.round_clock, 0.1)))
		while not arena.finished:
			await physics_frame
		print("MATCH players=", count, " points=", arena.actors.map(func(skater): return skater.score), " causes=", causes, " rounds=", times)
		assert(times.size() == 5 and times.max() < 100.0 and arena.match_report().size() == count)
		close()
		await ticks(2)
	print("TEST_RESULT: PASS")
	quit()
