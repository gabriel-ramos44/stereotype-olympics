extends Camera3D
## One local view of the shared carriage; no split screen or network ownership.

const Scenery = preload("res://scripts/minigames/japan_subway/subway_scenery.gd")
var scenery: Scenery

func frame_slot(slot: int) -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	size = 9.2
	near = 0.1
	far = 60.0
	var side := signf(Scenery.SLOTS[slot].x)
	if scenery != null:
		scenery.show_far_wall(side)
	position = Vector3(side * 7.0, 8.7, 10.0)
	look_at(Vector3(0, 0.7, 0.5))
	current = true
