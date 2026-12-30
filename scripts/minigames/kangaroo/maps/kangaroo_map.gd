extends Node3D
## Map-owned geometry, lighting and recovery configuration.
@export_node_path("Marker3D") var spawn_marker := NodePath("Spawn")
@export var fall_height := -5.0
@export var initial_yaw := 0.0

func spawn_position() -> Vector3:
	return (get_node(spawn_marker) as Marker3D).global_position

func spawn_yaw() -> float:
	return global_rotation.y + initial_yaw
