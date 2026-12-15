extends "res://scripts/minigames/kangaroo/bhop_settings.gd"
## Accessible hopping: all horizontal tuning here is in metres/seconds.
@export var speed_limit := 10.5
@export var hop_gain := 0.7
@export var run_acceleration := 32.0
@export var air_acceleration := 14.0
@export var turn_rate := 4.5
@export var sharp_turn_drag := 1.8

func begin_jump(horizontal: Vector3, direction: Vector3, input_strength: float) -> Vector3:
	if input_strength < 0.01:
		return horizontal.limit_length(speed_limit)
	var speed := horizontal.length()
	# No minimum-speed teleport: build from the actual momentum on each hop.
	return (horizontal.normalized() if speed > 0.01 else direction) * minf(speed + hop_gain * input_strength, speed_limit)

func accelerate(horizontal: Vector3, direction: Vector3, wish_speed: float, airborne: bool, delta: float) -> Vector3:
	var speed := horizontal.length()
	if speed < 0.01:
		return direction * minf(wish_speed, (air_acceleration if airborne else run_acceleration) * delta)
	var current := Vector2(horizontal.x, horizontal.z).normalized()
	var desired := Vector2(direction.x, direction.z)
	var angle := current.angle_to(desired)
	var turn := clampf(angle, -turn_rate * delta, turn_rate * delta)
	var heading := current.rotated(turn)
	# Only sharp changes shed momentum; smooth steering preserves the hop chain.
	var corner := maxf(absf(angle) - deg_to_rad(35), 0)
	speed *= exp(-sharp_turn_drag * corner * delta)
	if speed < wish_speed:
		speed = move_toward(speed, wish_speed, (air_acceleration if airborne else run_acceleration) * delta)
	return Vector3(heading.x, 0, heading.y) * minf(speed, speed_limit)
