extends RefCounted
## Plans same-flow merges using vehicle geometry and visible motion, never runners.
const Vehicle = preload("res://scripts/minigames/street/street_vehicle.gd")
var traffic: Node3D
var rng := RandomNumberGenerator.new()
var following_z := {}
var same_flow := {}
var speed_cache_active := false

func reset(seed_value: int) -> void:
	same_flow.clear()
	following_z.clear()
	speed_cache_active = false
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	for vehicle in traffic.vehicles:
		vehicle.decision_time = rng.randf_range(1.0, 4.0)
		if not same_flow.has(vehicle.direction):
			same_flow[vehicle.direction] = []
		same_flow[vehicle.direction].append(vehicle)

func begin_speed_updates() -> void:
	# Only Z is cached: sequential speed changes affect X, but never the merge curve.
	for vehicle in traffic.moving_vehicles:
		following_z[vehicle] = vehicle.predicted_position(0.4).z
	speed_cache_active = true

func end_speed_updates() -> void:
	speed_cache_active = false

func future_z(vehicle: AnimatableBody3D) -> float:
	return following_z[vehicle] if speed_cache_active else vehicle.predicted_position(0.4).z

func shares_lateral_path(vehicle: Vehicle, other: Vehicle, destination_z: float, margin: float, horizon := 0.0) -> bool:
	var other_z: float = other.change_to_z if other.change_target >= 0 else other.position.z
	var low: float = minf(other.position.z, other_z)
	var high: float = maxf(other.position.z, other_z)
	if absf(other.position.x) + other.speed * horizon >= traffic.LIMIT + other.dimensions.x * 0.5:
		# A recycled car returns to its original lane, not necessarily its current lane.
		low = minf(low, other.initial_z)
		high = maxf(high, other.initial_z)
	var padding: float = (vehicle.dimensions.z + other.dimensions.z) * 0.5 + margin
	return maxf(vehicle.position.z, destination_z) + padding >= low and minf(vehicle.position.z, destination_z) - padding <= high

func tick(delta: float) -> void:
	for vehicle in traffic.moving_vehicles:
		if vehicle.motorcycle or vehicle.change_target >= 0:
			continue
		vehicle.decision_time -= delta
		if vehicle.decision_time > 0:
			continue
		vehicle.decision_time = rng.randf_range(2.4, 5.5)
		var side := -1 if rng.randf() < 0.5 else 1
		for destination in [vehicle.lane + side, vehicle.lane - side]:
			if can_change(vehicle, destination):
				vehicle.begin_change(destination, traffic.LANES[destination])
				break

func can_change(vehicle: Vehicle, destination: int) -> bool:
	if vehicle.motorcycle or vehicle.change_target >= 0 or destination < 0 or destination >= traffic.LANES.size() or absi(destination - vehicle.lane) != 1:
		return false
	if traffic.DIRECTIONS[destination] != vehicle.direction:
		return false
	var duration: float = vehicle.PREPARATION_TIME + vehicle.CHANGE_TIME
	if absf(vehicle.position.x + vehicle.direction * vehicle.speed * duration) > traffic.LIMIT - 5.0:
		return false
	var path := PackedVector3Array()
	for sample in range(1, 13):
		var time := duration * sample / 12.0
		var next: Vector3 = vehicle.position + Vector3.RIGHT * vehicle.speed * vehicle.direction * time
		next.z = lerpf(vehicle.position.z, traffic.LANES[destination], smoothstep(vehicle.PREPARATION_TIME, duration, time))
		path.append(next)
	for other: Vehicle in traffic.vehicles:
		if other == vehicle or not shares_lateral_path(vehicle, other, traffic.LANES[destination], 0.18, duration):
			continue
		var half: Vector3 = (vehicle.dimensions + other.dimensions) * 0.5 + Vector3(0.8, 0.1, 0.18)
		var from: Vector3 = vehicle.position - other.position
		var end_x := other.position.x + other.direction * other.speed * duration
		var edge: float = traffic.LIMIT + other.dimensions.x * 0.5
		if maxf(absf(other.position.x), absf(end_x)) < edge - 0.0001:
			var relative_end: float = path[-1].x - end_x
			if minf(from.x, relative_end) > half.x + 0.0001 or maxf(from.x, relative_end) < -half.x - 0.0001:
				continue
		var previous_other: Vector3 = other.position
		for sample in range(1, 13):
			var time := duration * sample / 12.0
			var next: Vector3 = path[sample - 1]
			var other_position: Vector3 = traffic.predicted_vehicle(other, time)
			var relative: Vector3 = next - other_position
			if absf(other_position.x - previous_other.x) < traffic.LIMIT and Vehicle.segment_box(from, relative, half):
				return false
			from = relative
			previous_other = other_position
	return true

func update_speed(vehicle: Vehicle, delta: float) -> void:
	var desired: float = vehicle.cruise_speed
	if vehicle.motorcycle:
		desired = traffic.scooter_packs.desired_speed(vehicle)
	var hard_speed := INF
	var next_z := future_z(vehicle)
	var origin := vehicle.position
	var direction := vehicle.direction
	var size := vehicle.dimensions
	# Bound both constraints before querying a neighbour's speed or lateral path.
	# Other speeds are nonnegative; desired can only decrease inside this loop.
	var max_extra := maxf(1.2 + maxf(desired, 0.0) / 1.8, 0.15 + maxf(vehicle.speed, desired) * delta)
	for other: Vehicle in same_flow[direction]:
		var other_position := other.position
		var gap := (other_position.x - origin.x) * direction
		if gap <= 0:
			continue
		var half_length := (size.x + other.dimensions.x) * 0.5
		if gap > half_length + max_extra + 0.00001:
			continue
		var clearance := half_length + 1.2
		# Beyond both following constraints this vehicle cannot affect the result.
		var soft_limit: float = clearance + maxf(0, desired - other.speed) / 1.8
		var hard_limit: float = half_length + 0.15 + maxf(vehicle.speed, desired) * delta
		if gap > maxf(soft_limit, hard_limit):
			continue
		# Include a merging neighbour before it occupies the entire lane/corridor.
		var lateral: float = absf(origin.z - other_position.z)
		var future_lateral: float = absf(next_z - future_z(other))
		if minf(lateral, future_lateral) > (vehicle.dimensions.z + other.dimensions.z) * 0.5 + 0.18:
			continue
		desired = minf(desired, maxf(0.0, other.speed + (gap - clearance) * 1.8))
		hard_speed = minf(hard_speed, maxf(0.0, gap - (vehicle.dimensions.x + other.dimensions.x) * 0.5 - 0.15) / delta)
	vehicle.speed = move_toward(vehicle.speed, desired, (12.0 if desired < vehicle.speed else 2.5) * delta)
	vehicle.speed = minf(vehicle.speed, hard_speed)

func can_advance_change(vehicle: Vehicle, delta: float) -> bool:
	if vehicle.change_target < 0 or vehicle.change_time + delta <= vehicle.PREPARATION_TIME:
		return true
	var next: Vector3 = vehicle.predicted_position(delta)
	for other: Vehicle in traffic.vehicles:
		if other == vehicle:
			continue
		var half: Vector3 = (vehicle.dimensions + other.dimensions) * 0.5 + Vector3(0.20, 0.05, 0.10)
		var wraps: bool = absf(other.position.x) + other.speed * delta >= traffic.LIMIT + other.dimensions.x * 0.5
		if not wraps and absf(vehicle.position.x - other.position.x) > half.x + (absf(vehicle.speed) + absf(other.speed)) * delta:
			continue
		if not shares_lateral_path(vehicle, other, next.z, 0.10, delta):
			continue
		if Vehicle.segment_box(vehicle.position - other.position, next - traffic.predicted_vehicle(other, delta), half):
			return false
	return true
