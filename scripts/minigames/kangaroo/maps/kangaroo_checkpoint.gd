extends StaticBody3D
## Attach to any landing surface, with recovery offset in local coordinates.
@export var respawn_offset := Vector3(0, .62, 0)
@export var respawn_yaw := 0.0

func _ready() -> void:
	set_meta("checkpoint_origin", respawn_offset)
	set_meta("checkpoint_yaw", global_rotation.y + respawn_yaw)
