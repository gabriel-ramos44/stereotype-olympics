extends RefCounted

# Shared India movement integration. The caller decides input, actions and pose.
static func step(body: CharacterBody3D, desired: Vector3, delta: float, grounded: bool, jumping: bool) -> void:
	var acceleration := 22.0 if grounded else 8.0
	if desired.length_squared() < 0.01:
		acceleration = 30.0 if grounded else 3.0
	body.velocity.x = move_toward(body.velocity.x, desired.x, acceleration * delta)
	body.velocity.z = move_toward(body.velocity.z, desired.z, acceleration * delta)
	if not grounded:
		body.velocity.y -= 22.0 * delta
	elif not jumping:
		body.velocity.y = -0.5
	body.move_and_slide()
