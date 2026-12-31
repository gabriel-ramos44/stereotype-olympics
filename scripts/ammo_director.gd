extends Node
const PREVIEW := 1.5
const PLAYER_CLEARANCE := 4.0
const PICKUP_CLEARANCE := 6.0
var arena: Node3D
var history: Dictionary = {}
var elapsed := 0.0
var initialized := false
var walkable: Dictionary = {}
var routes: Dictionary = {}

func safe(at: Vector3, pickup: Area3D) -> bool:
	for actor in arena.living_actors():
		if actor.health > 0 and actor.position.distance_to(at) < PLAYER_CLEARANCE:
			return false
	for other in arena.pickups:
		if other != pickup and other.display.visible and other.position.distance_to(at) < PICKUP_CLEARANCE:
			return false
	var shape := CylinderShape3D.new()
	shape.radius = 0.9
	shape.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	query.transform.origin = at + Vector3.UP * 0.95
	return arena.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func choose(pickup: Area3D) -> bool:
	var options: Array = []
	var cells: Array = arena.living_actors().map(func(actor: Node3D): return walkable_cell(actor.position))
	for at in arena.environment_builder.get_ammo_positions():
		if not safe(at, pickup):
			continue
		var gap := access_gap(at, cells)
		if gap == INF:
			continue
		var recent := maxf(0, 20 - (elapsed - float(history.get(at, -100))))
		options.append([gap + recent + randf_range(0, 4), at])
	if options.is_empty():
		return false
	options.sort_custom(func(a, b): return a[0] < b[0])
	pickup.position = options[randi_range(0, mini(2, options.size() - 1))][1]
	history[pickup.position] = elapsed
	pickup.cooldown = PREVIEW
	pickup.selected = true
	pickup.display.show()
	pickup.update_availability()
	return true

func _physics_process(delta: float) -> void:
	if walkable.is_empty():
		build_walkable()
	if arena.finished or arena.countdown_left > 0:
		return
	elapsed += delta
	if not initialized:
		initialized = true
		for pickup in arena.pickups:
			pickup.cooldown = PREVIEW
			pickup.selected = false
			pickup.display.hide()
	for pickup in arena.pickups:
		if not pickup.selected and pickup.cooldown <= PREVIEW:
			if not choose(pickup):
				pickup.cooldown = PREVIEW + 1.0
		elif pickup.selected and pickup.cooldown <= 0 and not pickup.was_available:
			if safe(pickup.position, pickup):
				pickup.update_availability()
			else:
				pickup.selected = false
				pickup.display.hide()
				pickup.cooldown = 1.0


func build_walkable() -> void:
	var shape := CylinderShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	var bounds: Rect2 = arena.environment_builder.PLAY_AREA
	for x in range(int(bounds.position.x), int(bounds.end.x)):
		for z in range(int(bounds.position.y), int(bounds.end.y)):
			query.transform.origin = Vector3(x + 0.5, 0.95, z + 0.5)
			if arena.get_world_3d().direct_space_state.intersect_shape(query).is_empty():
				walkable[Vector2i(x, z)] = true
	# The supply places never move, so their walking distances are measured once.
	for at in arena.environment_builder.get_ammo_positions():
		routes[at] = route_costs(at)

func walkable_cell(origin: Vector3) -> Vector2i:
	var start := Vector2i(floori(origin.x), floori(origin.z))
	if not walkable.has(start):
		var closest := INF
		for cell in walkable:
			var distance: float = Vector2(cell).distance_squared_to(Vector2(origin.x, origin.z))
			if distance < closest:
				closest = distance
				start = cell
	return start

func route_costs(origin: Vector3) -> Dictionary:
	var start := walkable_cell(origin)
	var costs := {start: 0}
	var queue := [start]
	var cursor := 0
	while cursor < queue.size():
		var cell: Vector2i = queue[cursor]
		cursor += 1
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var neighbor: Vector2i = cell + direction
			if walkable.has(neighbor) and not costs.has(neighbor):
				costs[neighbor] = costs[cell] + 1
				queue.append(neighbor)
	return costs

## Difference between the longest and the shortest walk among the living.
func access_gap(at: Vector3, cells: Array) -> float:
	var nearest := INF
	var farthest := 0.0
	for cell in cells:
		var cost: float = routes[at].get(cell, INF)
		nearest = minf(nearest, cost)
		farthest = maxf(farthest, cost)
	return INF if farthest == INF else farthest - nearest
