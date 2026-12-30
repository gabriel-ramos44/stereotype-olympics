extends Resource
const METERS_PER_UNIT := 0.0254
@export var max_speed := 250.0
@export var gravity := 800.0
@export var jump_speed := 301.993377
@export var max_fall_speed := 3500.0
@export var friction := 4.0
@export var stop_speed := 75.0
## Accessible hopping: all horizontal tuning here is in metres/seconds.
@export var speed_limit := 10.5
@export var hop_gain := 0.7
@export var run_acceleration := 32.0
@export var air_acceleration := 14.0
@export var turn_rate := 4.5
@export var sharp_turn_drag := 1.8

func apply_friction(horizontal: Vector3, delta: float) -> Vector3:
	var speed := horizontal.length()
	if speed < 0.00001:
		return Vector3.ZERO
	var drop := maxf(speed, stop_speed * METERS_PER_UNIT) * friction * delta
	return horizontal * maxf(speed - drop, 0.0) / speed

func begin_jump(horizontal: Vector3, direction: Vector3, input_strength: float) -> Vector3:
	if input_strength < 0.01:
		return horizontal.limit_length(speed_limit)
	var speed := horizontal.length()
	# No minimum-speed teleport: build from the actual momentum on each hop.
	return (horizontal.normalized() if speed > 0.35 else direction) * minf(speed + hop_gain * input_strength, speed_limit)

func accelerate(horizontal: Vector3, direction: Vector3, wish_speed: float, airborne: bool, delta: float) -> Vector3:
	if not airborne:
		# Ground input removes small sideways residue directly instead of orbiting it.
		var along := horizontal.dot(direction)
		var lateral := horizontal-direction*along
		lateral = lateral.move_toward(Vector3.ZERO,run_acceleration*delta)
		along = move_toward(along,wish_speed,run_acceleration*delta)
		return (direction*along+lateral).limit_length(speed_limit)
	var speed := horizontal.length()
	if speed < 0.01:
		return direction * minf(wish_speed, (air_acceleration if airborne else run_acceleration) * delta)
	var current := Vector2(horizontal.x, horizontal.z).normalized()
	var desired := Vector2(direction.x, direction.z)
	var angle := current.angle_to(desired)
	if absf(angle) > deg_to_rad(135):
		# Reverse along the velocity vector instead of choosing a circular turn.
		return horizontal.move_toward(direction * wish_speed, (air_acceleration if airborne else run_acceleration) * delta).limit_length(speed_limit)
	var turn := clampf(angle, -turn_rate * delta, turn_rate * delta)
	var heading := current.rotated(turn)
	# Only sharp changes shed momentum; smooth steering preserves the hop chain.
	var corner := maxf(absf(angle) - deg_to_rad(35), 0)
	speed *= exp(-sharp_turn_drag * corner * delta)
	if speed < wish_speed:
		speed = move_toward(speed, wish_speed, (air_acceleration if airborne else run_acceleration) * delta)
	return Vector3(heading.x, 0, heading.y) * minf(speed, speed_limit)
