extends Resource
## Source units are inches; keep server parameters in their original units.
const METERS_PER_UNIT := 0.0254
@export var max_speed := 250.0
@export var ground_accelerate := 5.0
@export var air_accelerate := 1000.0
@export var air_wish_speed_cap := 30.0
@export var friction := 4.0
@export var stop_speed := 75.0
@export var gravity := 800.0
@export var jump_speed := 301.993377
@export var max_fall_speed := 3500.0

func begin_jump(horizontal: Vector3, _direction: Vector3, _input_strength: float) -> Vector3:
	return horizontal

func accelerate(horizontal: Vector3, direction: Vector3, wish_speed: float, airborne: bool, delta: float) -> Vector3:
	var projected_limit := minf(wish_speed, air_wish_speed_cap * METERS_PER_UNIT) if airborne else wish_speed
	var remaining := projected_limit - horizontal.dot(direction)
	if remaining <= 0.0:
		return horizontal
	# Source's legacy air acceleration uses uncapped wishspeed for acceleration.
	var rate := air_accelerate if airborne else ground_accelerate
	return horizontal + direction * minf(remaining, rate * wish_speed * delta)

func apply_friction(horizontal: Vector3, delta: float) -> Vector3:
	var speed := horizontal.length()
	if speed < 0.00001:
		return Vector3.ZERO
	var drop := maxf(speed, stop_speed * METERS_PER_UNIT) * friction * delta
	return horizontal * maxf(speed - drop, 0.0) / speed
