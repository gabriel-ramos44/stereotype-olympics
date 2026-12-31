extends Camera3D
## Follows a fighter from behind once the local player is out.
const DISTANCE := 3.3
const HEIGHT := 0.95
const MARGIN := 0.25
var subject: CharacterBody3D
var focus := Vector3.ZERO
var angle := 0.0

func watch(fighter: CharacterBody3D) -> void:
	subject = fighter
	focus = aim_point()
	angle = fighter.rotation.y
	place()
	make_current()

func aim_point() -> Vector3:
	return subject.global_position + Vector3.UP * (1.25 if subject.life > 0 else 0.5)

func _process(delta: float) -> void:
	if not current or subject == null:
		return
	focus = focus.lerp(aim_point(), 1.0 - exp(-9.0 * delta))
	angle = lerp_angle(angle, subject.rotation.y, 1.0 - exp(-2.5 * delta))
	place()

func place() -> void:
	var goal := focus + Vector3(sin(angle) * DISTANCE, HEIGHT, cos(angle) * DISTANCE)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(focus, goal, 1))
	if not hit.is_empty():
		goal = focus.move_toward(goal, maxf(0.4, focus.distance_to(hit.position) - MARGIN))
	look_at_from_position(goal, focus + Vector3.UP * 0.15)
