extends Camera3D
## Fixed orthographic viewing angle; only the focus position follows the runner.
const OFFSET := Vector3(12, 22, 18)
## Keeps runners at the pavement ends framed without revealing where traffic wraps.
const SIDE_LIMIT := 15.0
var actor: CharacterBody3D
var focus := Vector3.ZERO
var initialized := false
var follow_speed := 8.0
var finish_z := -13.5

func _ready() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	size = 15.0
	# The sun shadow is fitted to this range.
	far = 60.0
	rotation = Basis.looking_at(-OFFSET.normalized()).get_euler()

func ground_direction(input: Vector2) -> Vector3:
	var right := Vector3(global_basis.x.x, 0, global_basis.x.z).normalized()
	var back := Vector3(global_basis.z.x, 0, global_basis.z.z).normalized()
	return (right * input.x + back * input.y).limit_length()

func _process(delta: float) -> void:
	if not is_instance_valid(actor):
		return
	var desired := Vector3(clampf(actor.position.x, -SIDE_LIMIT, SIDE_LIMIT), 0.4, clampf(actor.position.z - 4.0, finish_z + 1.0, 4))
	if not initialized:
		focus = desired
		initialized = true
	else:
		focus = focus.lerp(desired, 1.0 - exp(-follow_speed * delta))
	global_position = focus + OFFSET
