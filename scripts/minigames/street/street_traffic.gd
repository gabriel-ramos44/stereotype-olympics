extends Node3D

const Vehicle = preload("res://scripts/minigames/street/street_vehicle.gd")
const ScooterPacks = preload("res://scripts/minigames/street/street_scooter_packs.gd")
var LANES := [6.0, 3.0, 0.0, -4.0, -7.0, -10.0]
const SPEEDS := [7.0, 10.0, 8.5, 11.0, 7.5, 9.5]
const DIRECTIONS := [1.0, 1.0, 1.0, -1.0, -1.0, -1.0]
var CORRIDORS := [4.5, 1.5, -5.5, -8.5]
var z_offset := 0.0
const LIMIT := 36.0
signal actor_hit(actor: CharacterBody3D, direction: Vector3, speed: float)
signal step_completed
var arena: Node3D
var vehicles: Array[AnimatableBody3D] = []
var moving_vehicles: Array[AnimatableBody3D] = []
var flow_enabled := [true, true]
var previous_positions := {}
var frame_starts := {}
var frame_ends := {}
@export var traffic_seed := 0
@export var rider_appearance: Resource
var round_rng := RandomNumberGenerator.new()
var round_seed := 0
@export var lane_changes_enabled := true
var lane_changes: RefCounted
var scooter_packs: RefCounted

func _ready() -> void:
	if rider_appearance == null:
		rider_appearance = preload("res://scripts/characters/character_catalog.gd").for_slot("street_crossing", 0, "scooter_rider")
	process_physics_priority = 5
	for index in LANES.size():
		LANES[index] += z_offset
	for index in CORRIDORS.size():
		CORRIDORS[index] += z_offset
	for lane in LANES.size():
		var dimensions := Vector3(3.6 if lane % 2 == 0 else 4.8, 1.0, 1.65)
		for index in 4:
			var vehicle := Vehicle.new()
			vehicle.dimensions = dimensions
			vehicle.lane = lane
			vehicle.speed = SPEEDS[lane]
			vehicle.direction = DIRECTIONS[lane]
			vehicle.cruise_speed = vehicle.speed
			vehicle.initial_lane = lane
			vehicle.initial_z = LANES[lane]
			vehicle.initial_x = -30.0 + index * 18.0 + lane * 1.1
			vehicle.position = Vector3(vehicle.initial_x, 0.55, LANES[lane])
			vehicle.configure(lane * 4 + index)
			add_child(vehicle)
			vehicles.append(vehicle)
	for corridor in CORRIDORS.size():
		for index in ScooterPacks.PER_CORRIDOR:
			var bike := Vehicle.new()
			bike.motorcycle = true
			bike.dimensions = Vector3(1.6, 0.9, 0.45)
			bike.lane = -1
			bike.initial_lane = -1
			bike.speed = 12.0 + corridor
			bike.cruise_speed = bike.speed
			bike.direction = 1.0 if corridor < 2 else -1.0
			bike.initial_x = -23.0 + index * 36.0 + corridor * 3.0
			bike.initial_z = CORRIDORS[corridor]
			bike.position = Vector3(bike.initial_x, 0.50, bike.initial_z)
			bike.configure(corridor * 2 + index, rider_appearance)
			add_child(bike)
			vehicles.append(bike)
	lane_changes = preload("res://scripts/minigames/street/street_lane_changes.gd").new()
	lane_changes.traffic = self
	scooter_packs = ScooterPacks.new()
	scooter_packs.traffic = self
	moving_vehicles.assign(vehicles)
	reset()

func set_flow_enabled(flow: int, enabled: bool) -> void:
	if flow_enabled[flow] == enabled:
		return
	flow_enabled[flow] = enabled
	moving_vehicles.clear()
	for vehicle in vehicles:
		var bank := 0 if vehicle.direction > 0 else 1
		var active: bool = flow_enabled[bank]
		vehicle.visible = active
		vehicle.collision_layer = 4 if active else 0
		if active:
			moving_vehicles.append(vehicle)

func _physics_process(delta: float) -> void:
	if arena.running:
		step(delta)

func step(delta: float) -> void:
	for actor in arena.actors:
		frame_starts[actor] = previous_positions.get(actor, actor.position)
		frame_ends[actor] = actor.position
	var elapsed := 0.0
	while elapsed < delta - 0.000001:
		var slice := minf(0.04, delta - elapsed)
		step_slice(slice, elapsed / delta, (elapsed + slice) / delta)
		elapsed += slice
	for actor in arena.actors:
		previous_positions[actor] = actor.position
	step_completed.emit()

func step_slice(delta: float, first: float, last: float) -> void:
	if lane_changes_enabled:
		lane_changes.tick(delta)
		lane_changes.begin_speed_updates()
		for vehicle in moving_vehicles:
			lane_changes.update_speed(vehicle, delta)
		lane_changes.end_speed_updates()
	var starts := PackedVector3Array()
	var ends := PackedVector3Array()
	var runner_min_z := PackedFloat64Array()
	var runner_max_z := PackedFloat64Array()
	for actor in arena.actors:
		starts.append(frame_starts[actor].lerp(frame_ends[actor], first))
		ends.append(frame_starts[actor].lerp(frame_ends[actor], last))
		var radius: float = actor.body_shape.shape.radius
		runner_min_z.append(minf(starts[-1].z, ends[-1].z) - radius)
		runner_max_z.append(maxf(starts[-1].z, ends[-1].z) + radius)
	for vehicle: Vehicle in moving_vehicles:
		var from := vehicle.position
		var allow_lateral: bool = not lane_changes_enabled or lane_changes.can_advance_change(vehicle, delta)
		var to: Vector3 = vehicle.advance(delta, allow_lateral)
		vehicle.position = to
		var half_width := vehicle.dimensions.z * 0.5 + 0.00001
		var low := minf(from.z, to.z) - half_width
		var high := maxf(from.z, to.z) + half_width
		for index in starts.size():
			if low > runner_max_z[index] or high < runner_min_z[index]:
				continue
			var actor: CharacterBody3D = arena.actors[index]
			var previous := starts[index]
			var current := ends[index]
			var shape: CapsuleShape3D = actor.body_shape.shape
			if vehicle.hits_segment(previous, current, shape.radius, shape.height, from, to) and arena.can_vehicle_hit(actor):
				var impact := (to - from).normalized()
				if impact.length_squared() < 0.01:
					impact = Vector3.RIGHT * vehicle.direction
				actor_hit.emit(actor, impact, vehicle.speed)
				frame_starts[actor] = actor.position
				frame_ends[actor] = actor.position
				starts[index] = actor.position
				ends[index] = actor.position
				runner_min_z[index] = actor.position.z - shape.radius
				runner_max_z[index] = actor.position.z + shape.radius
		if to.x > LIMIT + vehicle.dimensions.x * 0.5:
			wrap_vehicle(vehicle, -LIMIT - vehicle.dimensions.x * 0.5)
		elif to.x < -LIMIT - vehicle.dimensions.x * 0.5:
			wrap_vehicle(vehicle, LIMIT + vehicle.dimensions.x * 0.5)

func wrap_vehicle(vehicle: AnimatableBody3D, entrance_x: float) -> void:
	for other in vehicles:
		if other == vehicle:
			continue
		var half: Vector3 = (vehicle.dimensions + other.dimensions) * 0.5
		if absf(other.position.z - vehicle.initial_z) < half.z + 0.2 and absf(other.position.x - entrance_x) < half.x + 1.2:
			# Wait offscreen instead of recycling into an occupied lane.
			vehicle.position.x = -entrance_x + vehicle.direction
			vehicle.speed = 0.0
			return
	vehicle.reset()
	vehicle.position.x = entrance_x

func sync_actor(actor: CharacterBody3D) -> void:
	previous_positions[actor] = actor.position

func reset() -> void:
	if traffic_seed == 0:
		round_rng.randomize()
	else:
		round_rng.seed = traffic_seed
	round_seed = round_rng.seed
	# Jitter spaced slots instead of independently placing cars into occupied space.
	for lane in LANES.size():
		var phase := round_rng.randf_range(-8.0, 8.0)
		for slot in 4:
			var vehicle = vehicles[lane * 4 + slot]
			vehicle.initial_x = wrapf(-30.0 + slot * 18.0 + phase + round_rng.randf_range(-2.0, 2.0), -LIMIT, LIMIT)
			var profile := round_rng.randf()
			var factor: float
			if profile < 0.25:
				factor = round_rng.randf_range(0.68, 0.82)
			elif profile < 0.75:
				factor = round_rng.randf_range(0.90, 1.05)
			else:
				factor = round_rng.randf_range(1.15, 1.28)
			vehicle.cruise_speed = SPEEDS[lane] * factor
	scooter_packs.reset(round_rng)
	for vehicle in vehicles:
		vehicle.reset()
	if lane_changes != null:
		lane_changes.reset(round_rng.randi_range(1, 2147483647))
	previous_positions.clear()
	for actor in arena.actors:
		sync_actor(actor)

func can_cross(x: float, lane: int, seconds: float) -> bool:
	for vehicle in vehicles:
		var future_position: Vector3 = vehicle.predicted_position(seconds)
		var margin_z: float = vehicle.dimensions.z * 0.5 + 0.4
		if maxf(vehicle.position.z, future_position.z) + margin_z < LANES[lane] - 1.5 or minf(vehicle.position.z, future_position.z) - margin_z > LANES[lane] + 1.5:
			continue
		var future: float = vehicle.position.x + vehicle.direction * vehicle.speed * seconds
		var margin: float = vehicle.dimensions.x * 0.5 + 0.65
		if x >= minf(vehicle.position.x, future) - margin and x <= maxf(vehicle.position.x, future) + margin:
			return false
	return true

func can_cross_route(x: float, start_z: float, end_z: float) -> bool:
	var distance := absf(end_z - start_z)
	var acceleration_time := 5.0 / 18.0
	var duration := distance / 5.0 + acceleration_time
	var samples := ceili(duration / 0.12)
	for vehicle: Vehicle in vehicles:
		var car_from := vehicle.position
		var last_position := vehicle.predicted_position(duration)
		var edge := LIMIT + vehicle.dimensions.x * 0.5
		# Without recycling, X is linear and the merge curve is monotonic in Z.
		# Recycled paths retain the original per-sample boundary handling.
		if absf(car_from.x) <= edge and absf(last_position.x) <= edge:
			var reach := vehicle.dimensions.x * 0.5 + 0.48001
			if x < minf(car_from.x, last_position.x) - reach or x > maxf(car_from.x, last_position.x) + reach:
				continue
			var width := vehicle.dimensions.z * 0.5 + 0.48001
			if distance > 1.5 and (maxf(car_from.z, last_position.z) + width < start_z - distance - 0.01 or minf(car_from.z, last_position.z) - width > start_z + 0.01):
				continue
		var runner_from := Vector3(x, 0, start_z)
		for sample in range(1, samples + 1):
			var time := duration * sample / samples
			var travelled: float
			if time < acceleration_time:
				travelled = 9.0 * time * time
			elif time > duration - acceleration_time:
				travelled = distance - 9.0 * pow(duration - time, 2)
			else:
				travelled = 5.0 * (time - acceleration_time * 0.5)
			var runner_to := Vector3(x, 0, start_z - travelled)
			var car_to := predicted_vehicle(vehicle, time)
			if absf(car_to.x - car_from.x) < LIMIT and vehicle.hits_segment(runner_from, runner_to, 0.48, 1.8, car_from, car_to):
				return false
			runner_from = runner_to
			car_from = car_to
	return true

func predicted_vehicle(vehicle: AnimatableBody3D, seconds: float) -> Vector3:
	var result: Vector3 = vehicle.predicted_position(seconds)
	var edge: float = LIMIT + vehicle.dimensions.x * 0.5
	if result.x > edge and vehicle.speed > 0:
		var remaining: float = seconds - (edge - vehicle.position.x) / vehicle.speed
		result.x = -edge + vehicle.cruise_speed * remaining
		result.z = vehicle.initial_z
	elif result.x < -edge and vehicle.speed > 0:
		var remaining: float = seconds - (vehicle.position.x + edge) / vehicle.speed
		result.x = edge - vehicle.cruise_speed * remaining
		result.z = vehicle.initial_z
	return result
