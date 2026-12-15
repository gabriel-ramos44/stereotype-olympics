extends AnimatableBody3D
## Model/collider and maneuver state. Traffic owns travel and swept contact detection.
var speed := 8.0
var direction := 1.0
var dimensions := Vector3(3.6, 1.0, 1.65)
var initial_x := 0.0
var lane := 0
var motorcycle := false
var cruise_speed := 8.0
var initial_z := 0.0
var initial_lane := 0
var change_target := -1
var change_from_z := 0.0
var change_to_z := 0.0
var change_time := 0.0
var decision_time := 0.0
var model: Node3D
var wheels: RefCounted
const PREPARATION_TIME := 0.45
const CHANGE_TIME := 1.2
signal lane_change_started(destination: int)
signal lane_change_completed(origin: int, destination: int)

func configure(variant: int, appearance: Resource = null) -> void:
	collision_layer = 4
	collision_mask = 0
	sync_to_physics = false
	preload("res://scripts/minigames/street/street_vehicle_models.gd").install(self, variant, appearance)
	model = get_node("VehicleModel")
	wheels = preload("res://scripts/minigames/street/street_wheels.gd").new()
	wheels.setup(model)

func reset() -> void:
	position.x = initial_x
	position.z = initial_z
	lane = initial_lane
	speed = cruise_speed
	change_target = -1
	change_time = 0.0
	if model != null:
		model.rotation.y = direction * PI * 0.5
	if wheels != null:
		wheels.reset()

func begin_change(destination: int, z: float) -> void:
	change_target = destination
	change_from_z = position.z
	change_to_z = z
	change_time = 0.0
	lane_change_started.emit(destination)

func predicted_position(seconds: float) -> Vector3:
	var result := position + Vector3.RIGHT * speed * direction * seconds
	if change_target >= 0:
		result.z = lerpf(change_from_z, change_to_z, smoothstep(PREPARATION_TIME, PREPARATION_TIME + CHANGE_TIME, change_time + seconds))
	return result

func advance(delta: float, allow_lateral := true) -> Vector3:
	var result := predicted_position(delta)
	if change_target >= 0:
		if allow_lateral:
			change_time += delta
		else:
			result.z = position.z
		if change_time >= PREPARATION_TIME + CHANGE_TIME:
			var origin := lane
			lane = change_target
			change_target = -1
			lane_change_completed.emit(origin, lane)
	var previous_heading := model.rotation.y
	var motion := result - position
	update_heading(motion, delta)
	if wheels != null:
		wheels.advance(motion.length(), angle_difference(previous_heading, model.rotation.y), delta)
	return result

func update_heading(motion: Vector3, delta: float) -> void:
	if model == null or motorcycle:
		return
	var straight := direction * PI * 0.5
	var heading := straight
	if motion.length_squared() > 0.000001:
		heading = atan2(motion.x, motion.z)
	# Follow the actual curve, including a blocked merge, with gentle steering.
	model.rotation.y = lerp_angle(model.rotation.y, heading, 1.0 - exp(-12.0 * delta))

func hits_segment(from: Vector3, to: Vector3, radius: float, height: float, old_position: Vector3, new_position: Vector3) -> bool:
	# Relative swept capsule bounds against a moving box; includes vertical jumping.
	var start := from + Vector3.UP * height * 0.5 - old_position
	var end := to + Vector3.UP * height * 0.5 - new_position
	var half := dimensions * 0.5 + Vector3(radius, height * 0.5, radius)
	return segment_box(start, end, half)

static func segment_box(start: Vector3, end: Vector3, half: Vector3) -> bool:
	var motion := end - start
	var enter := 0.0
	var leave := 1.0
	for axis in 3:
		if absf(motion[axis]) < 0.00001:
			if absf(start[axis]) > half[axis]:
				return false
		else:
			var first := (-half[axis] - start[axis]) / motion[axis]
			var last := (half[axis] - start[axis]) / motion[axis]
			enter = maxf(enter, minf(first, last))
			leave = minf(leave, maxf(first, last))
			if enter > leave:
				return false
	return true
