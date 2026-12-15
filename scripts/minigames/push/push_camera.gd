extends Camera3D

var actor: CharacterBody3D
var yaw := 0.0
var pitch := -0.16
var camera_height := 1.65

func look(relative: Vector2) -> void:
	yaw -= relative.x * 0.003
	pitch = clampf(pitch - relative.y * 0.003, -0.65, 0.6)

func _process(delta: float) -> void:
	if not is_instance_valid(actor):
		return
	camera_height = lerpf(camera_height, 0.95 if actor.crouching else 1.65, 1.0 - exp(-12.0 * delta))
	var pivot := actor.global_position + Vector3.UP * camera_height
	var desired := pivot + Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(0.75, 1.0, 4.8)
	var query := PhysicsRayQueryParameters3D.create(pivot, desired, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	global_position = hit.position + hit.normal * 0.2 if not hit.is_empty() else desired
	rotation = Vector3(pitch, yaw, 0)
