extends RefCounted
## Practice opponent. Takes bottles, looks for cuts that leave rivals on the smaller side, and runs from ice that will sink.
const Ice = preload("res://scripts/prototypes/lake/ice.gd")
const Skater = preload("res://scripts/prototypes/lake/skater.gd")
var arena: Node3D
var skater: Skater
var rng := RandomNumberGenerator.new()
## Seconds to notice that the ice below is going to sink.
var reaction := 0.4
var can_cut := true
var can_throw := true
var can_push := true
## Chance, at each thought, of throwing at the feet of a rival without cutting anything.
var temper := 0.05
var think := 0.0
var alarm := 0.0
var route: Array[int] = []
var target := Vector3.INF
var plan: Array[int] = []
var pouring := false
var leap := Vector2.INF

func _init(match_arena: Node3D, owned: Skater, random_seed: int) -> void:
	arena = match_arena
	skater = owned
	rng.seed = random_seed
	reaction = rng.randf_range(0.3, 0.6)

func reset() -> void:
	think = rng.randf_range(0.1, 0.4)
	alarm = 0.0
	route.clear()
	plan.clear()
	pouring = false
	target = Vector3.INF
	leap = Vector2.INF

func tick(delta: float) -> void:
	skater.steer = Vector3.ZERO
	skater.pour_held = false
	var ice: Ice = arena.ice
	var at := Ice.to_plane(skater.position)
	var here := ice.plate_at(at)
	if here == null or here.state == Ice.HOLE:
		if leap != Vector2.INF:
			skater.steer = Ice.to_floor(leap - at).normalized()
		return
	alarm = alarm + delta if ice.doomed()[here.index] else 0.0
	think -= delta
	if think <= 0.0:
		think = rng.randf_range(0.14, 0.26)
		decide(ice, here)
	if leap != Vector2.INF:
		var way := (leap - at).normalized()
		skater.steer = Ice.to_floor(way)
		if not ice.supports(at + way * 0.4, 0.05):
			skater.press_jump()
		return
	follow(ice, at, here)

func follow(ice: Ice, at: Vector2, here: Ice.Plate) -> void:
	skater.pour_held = pouring and here.index in plan
	while not route.is_empty() and (route[0] == here.index or at.distance_to(ice.plates[route[0]].center) < 0.3):
		route.pop_front()
	var goal := Vector2.INF
	if not route.is_empty():
		goal = ice.plates[route[0]].center
	elif pouring:
		# The cut is done. The next thought runs to the larger side.
		pouring = false
		plan.clear()
		alarm = reaction
		think = 0.0
	elif target != Vector3.INF:
		goal = Ice.to_plane(target)
	if goal == Vector2.INF or at.distance_to(goal) < 0.12:
		return
	var way := (goal - at).normalized()
	if ice.supports(at + way * 0.5) or not route.is_empty():
		skater.steer = Ice.to_floor(way)

func decide(ice: Ice, here: Ice.Plate) -> void:
	var gone := ice.doomed()
	leap = Vector2.INF
	if pouring:
		if here.state != Ice.LOOSE and plan.all(func(i: int): return ice.plates[i].state != Ice.HOLE):
			return
		pouring = false
		plan.clear()
	if gone[here.index]:
		plan.clear()
		if alarm >= reaction:
			escape(ice, here, gone)
		return
	route.clear()
	target = Vector3.INF
	if skater.held:
		if can_throw and throw_bottle(ice, gone):
			return
		if can_cut:
			prepare_cut(ice, here, gone)
			if not plan.is_empty():
				return
		keep_away(ice, here, gone, 2.2)
		return
	if can_push and attack(ice, gone):
		return
	var closest := INF
	for item in arena.bottles:
		var plate := ice.plate_at(Ice.to_plane(item.at))
		if plate == null or gone[plate.index]:
			continue
		var distance: float = arena.flat(item.at, skater.position)
		# A rival who is closer gets there first.
		for other: Skater in arena.alive():
			if other != skater and other.held == null and arena.flat(item.at, other.position) < distance - 0.4:
				distance += 3.0
		if distance < closest:
			closest = distance
			target = item.at
	if target != Vector3.INF:
		go_to(ice, here, ice.plate_at(Ice.to_plane(target)).index, gone)
	else:
		keep_away(ice, here, gone, 3.0)

## Shortest way over plates with zero in the blocked list. Empty when there is none.
func way_to(ice: Ice, from: int, goals: Dictionary, blocked: PackedByteArray) -> Array[int]:
	var came := {from: -1}
	var line := PackedInt32Array([from])
	var i := 0
	while i < line.size():
		var index := line[i]
		if goals.has(index):
			var result: Array[int] = []
			while index != -1:
				result.push_front(index)
				index = came[index]
			return result
		for other in ice.plates[index].near:
			if not came.has(other) and not blocked[other]:
				came[other] = index
				line.append(other)
		i += 1
	return []

func holes(ice: Ice) -> PackedByteArray:
	var result := PackedByteArray()
	for plate in ice.plates:
		result.append(int(plate.state == Ice.HOLE or plate.state != Ice.FIRM and plate.left < 0.3))
	return result

func go_to(ice: Ice, here: Ice.Plate, index: int, blocked: PackedByteArray) -> void:
	route = way_to(ice, here.index, {index: true}, blocked)
	if route.is_empty():
		target = Vector3.INF

func escape(ice: Ice, here: Ice.Plate, gone: PackedByteArray) -> void:
	target = Vector3.INF
	var safe := {}
	for i in gone.size():
		if not gone[i]:
			safe[i] = true
	route = way_to(ice, here.index, safe, holes(ice))
	# The edge of the cut is no place to stay.
	if not route.is_empty() or not arena.jump_enabled:
		return
	var at := Ice.to_plane(skater.position)
	var closest := 3.6
	for i: int in safe:
		var distance := ice.plates[i].center.distance_to(at)
		if distance < closest:
			closest = distance
			leap = ice.plates[i].center

## Steps back from rivals that come too close, towards the middle of the ice.
func keep_away(ice: Ice, here: Ice.Plate, gone: PackedByteArray, room: float) -> void:
	var best := here.index
	var most := -INF
	for i in [here.index] + Array(here.near):
		if gone[i]:
			continue
		var center := ice.plates[i].center
		var worth := -center.length() * 0.12 + rng.randf() * 0.1
		for j in ice.plates[i].near:
			worth += 0.0 if gone[j] else 0.15
		for other: Skater in arena.alive():
			if other != skater:
				worth += minf(0.0, center.distance_to(Ice.to_plane(other.position)) - room)
		if worth > most:
			most = worth
			best = i
	route = [best]

func rivals_plates(ice: Ice) -> PackedInt32Array:
	var result := PackedInt32Array()
	for other: Skater in arena.alive():
		var plate := ice.plate_at(Ice.to_plane(other.position)) if other != skater else null
		if plate:
			result.append(plate.index)
	return result

## Rivals left on the smaller side if these plates melt.
func caught(ice: Ice, gone: PackedByteArray, list: Array) -> Dictionary:
	var open := PackedByteArray()
	for value in gone:
		open.append(1 - value)
	for i: int in list:
		open[i] = 0
	var after := ice.doomed_without(open)
	var result := {"cut": 0, "feet": 0, "self": false, "after": after}
	for i in rivals_plates(ice):
		if gone[i] or not after[i]:
			continue
		result["feet" if i in list else "cut"] += 1
	var own := ice.plate_at(Ice.to_plane(skater.position))
	result.self = own != null and after[own.index] == 1
	return result

func prepare_cut(ice: Ice, here: Ice.Plate, gone: PackedByteArray) -> void:
	if not plan.is_empty() and (plan.any(func(i: int): return gone[i] == 1) or caught(ice, gone, plan).cut == 0):
		plan.clear()
	var rivals := rivals_plates(ice)
	if rivals.is_empty():
		return
	var edge := PackedInt32Array()
	var middle := ice.plates[rivals[rng.randi_range(0, rivals.size() - 1)]].center
	for plate in ice.plates:
		if not gone[plate.index] and plate.center.distance_to(middle) < 6.0 and (plate.near.size() < 6 or Array(plate.near).any(func(i: int): return gone[i] == 1)):
			edge.append(plate.index)
	var best := worth(ice, here, gone, plan) + 1.0 if not plan.is_empty() else 0.0
	if edge.size() > 1:
		for attempt in 5:
			var from := edge[rng.randi_range(0, edge.size() - 1)]
			var option := way_to(ice, from, {edge[rng.randi_range(0, edge.size() - 1)]: true}, gone)
			if option.is_empty() or option.size() > skater.vodka:
				continue
			var value := worth(ice, here, gone, option)
			if value > best:
				best = value
				plan = option
	if plan.is_empty():
		return
	if here.index == plan[0]:
		pouring = true
		route.assign(plan)
	else:
		go_to(ice, here, plan[0], gone)

func worth(ice: Ice, here: Ice.Plate, gone: PackedByteArray, option: Array[int]) -> float:
	var result := caught(ice, gone, option)
	if result.cut == 0:
		return -1.0
	return result.cut * 3.0 - option.size() * 0.2 - ice.plates[option[0]].center.distance_to(here.center) * 0.3

func throw_bottle(ice: Ice, gone: PackedByteArray) -> bool:
	var at := Ice.to_plane(skater.position)
	for other: Skater in arena.alive():
		if other == skater or arena.flat(other.position, skater.position) > arena.throw_range:
			continue
		var plate := ice.plate_at(Ice.to_plane(other.position))
		if plate == null or gone[plate.index]:
			continue
		for i in [plate.index] + Array(plate.near):
			var spot := ice.plates[i].center
			if ice.plates[i].state == Ice.HOLE or spot.distance_to(at) > arena.throw_range:
				continue
			var result := caught(ice, gone, ice.splash(spot, arena.SPLASH).map(func(item: Ice.Plate): return item.index))
			if not result.self and (result.cut > 0 and rng.randf() < 0.6 or result.feet > 0 and rng.randf() < temper):
				skater.aim = Ice.to_floor(spot)
				skater.press_hit()
				return true
	return false

## Goes for a rival with a bottle, or one that a push would send into the water.
func attack(ice: Ice, gone: PackedByteArray) -> bool:
	if skater.cooldown > 0.0:
		return false
	var closest := 3.2
	var victim: Skater
	for other: Skater in arena.alive():
		var distance: float = arena.flat(other.position, skater.position)
		if other == skater or other.protection_time > 0.0 or distance > closest:
			continue
		var way := Ice.to_plane(other.position - skater.position).normalized()
		var past := ice.plate_at(Ice.to_plane(other.position) + way * 2.0)
		var plate := ice.plate_at(Ice.to_plane(other.position))
		if plate and not gone[plate.index] and (other.held or past == null or gone[past.index]):
			closest = distance
			victim = other
	if victim == null:
		return false
	target = victim.position
	if closest < 1.35:
		skater.view_yaw = atan2(skater.position.x - victim.position.x, skater.position.z - victim.position.z)
		skater.press_hit()
	return true
