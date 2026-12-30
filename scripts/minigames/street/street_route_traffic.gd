extends Node3D
## Independent road streams, activated by every participant, never only the camera.
const Route = preload("res://scripts/minigames/street/street_route.gd")
const Traffic = preload("res://scripts/minigames/street/street_traffic.gd")
signal actor_hit(actor: CharacterBody3D, direction: Vector3, speed: float)
signal step_completed
var arena: Node3D
var section_count := 2
var streams: Array[Node3D] = []
var vehicles: Array[AnimatableBody3D] = []
var traffic_seed := 0
var lane_changes_enabled := true
var active_vehicle_count := 0
const AHEAD := 14.0
const BEHIND := 6.0

func _ready() -> void:
	process_physics_priority = 5
	for index in section_count:
		var stream := Traffic.new()
		stream.arena = arena
		stream.z_offset = -Route.SECTION_LENGTH * index
		add_child(stream)
		stream.set_physics_process(false)
		stream.actor_hit.connect(func(actor: CharacterBody3D, direction: Vector3, speed: float): actor_hit.emit(actor, direction, speed))
		streams.append(stream)
		vehicles.append_array(stream.vehicles)
	reset()

func _physics_process(delta: float) -> void:
	if arena.running:
		step(delta)

func update_interest() -> void:
	active_vehicle_count = 0
	for stream in streams:
		var was_sleeping: bool = stream.moving_vehicles.is_empty()
		for flow in 2:
			var low: float = stream.LANES[2 if flow == 0 else 5]
			var high: float = stream.LANES[0 if flow == 0 else 3]
			var margin := 1.5 if stream.flow_enabled[flow] else 0.0
			var needed := false
			for actor in arena.actors:
				if actor.has_meta("vacant"):
					continue
				if actor.position.z >= low - BEHIND - margin and actor.position.z <= high + AHEAD + margin:
					needed = true
					break
			# Keep a visible bank awake even near the camera clamp at the finish.
			if not needed and arena.camera.initialized:
				needed = bank_visible(low, high)
			stream.set_flow_enabled(flow, needed)
		if was_sleeping and not stream.moving_vehicles.is_empty():
			# Do not sweep runners from positions recorded before this stream slept.
			for actor in arena.actors:
				stream.sync_actor(actor)
		active_vehicle_count += stream.moving_vehicles.size()

func bank_visible(low: float, high: float) -> bool:
	var bounds := AABB(Vector3(-37, 0, low - 2), Vector3(74, 3, high - low + 4))
	var points := PackedVector2Array()
	for corner in 8:
		points.append(arena.camera.unproject_position(arena.to_global(bounds.get_endpoint(corner))))
	var hull := Geometry2D.convex_hull(points)
	var screen: Rect2 = arena.get_viewport().get_visible_rect().grow(32.0)
	var rectangle := PackedVector2Array([screen.position, Vector2(screen.end.x, screen.position.y), screen.end, Vector2(screen.position.x, screen.end.y)])
	return not Geometry2D.intersect_polygons(hull, rectangle).is_empty()

func step(delta: float) -> void:
	update_interest()
	for stream in streams:
		stream.lane_changes_enabled = lane_changes_enabled
		if not stream.moving_vehicles.is_empty():
			stream.step(delta)
	step_completed.emit()

func reset() -> void:
	for index in streams.size():
		streams[index].traffic_seed = 0 if traffic_seed == 0 else traffic_seed + index * 977
		streams[index].reset()
	update_interest()

func sync_actor(actor: CharacterBody3D) -> void:
	for stream in streams:
		stream.sync_actor(actor)

func can_cross_route(x: float, start_z: float, end_z: float) -> bool:
	for stream in streams:
		if minf(start_z, end_z) <= stream.LANES[0] + 2.0 and maxf(start_z, end_z) >= stream.LANES[-1] - 2.0:
			if not stream.can_cross_route(x, start_z, end_z):
				return false
	return true
