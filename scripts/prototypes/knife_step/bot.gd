extends Node
var decision := 0.0
var side := 1.0
var move := Vector2.ZERO
var feint_planned := false
var routes: AStar3D

func reset() -> void:
	decision = 0
	move = Vector2.ZERO
	feint_planned = false

func tick(actor: CharacterBody3D, actors: Array, delta: float, defer_contacts := false) -> void:
	var enemy: CharacterBody3D
	var nearest := INF
	for candidate in actors:
		var climb := absf(actor.position.y - candidate.position.y)
		var distance := actor.position.distance_to(candidate.position) + maxf(0, climb - 1.1) * 2.0
		if candidate.team_id != actor.team_id and candidate.life > 0 and distance < nearest:
			nearest = distance
			enemy = candidate
	if enemy == null:
		return
	nearest = actor.position.distance_to(enemy.position)
	var offset := actor.to_local(enemy.position)
	var pitch := clampf(atan2(offset.y, Vector2(offset.x, offset.z).length()), -0.65, 0.65)
	actor.weapon.rotation.x = move_toward(actor.weapon.rotation.x, pitch, delta * 3.0)
	var angle := atan2(-offset.x, -offset.z)
	actor.rotation.y += clampf(angle, -3.5 * delta, 3.5 * delta)
	decision -= delta
	if decision <= 0:
		decision = randf_range(0.09, 0.16)
		# Chase onto reachable cover when the ledge blocks a direct approach.
		var horizontal := Vector2(offset.x, offset.z).length()
		var can_climb := actor.is_on_floor() and offset.y > 0.65 and offset.y < 1.1
		if can_climb and horizontal < 2.9 and absf(angle) < 0.45 and blocked(actor, enemy, true):
			actor.request_jump()
			move = Vector2.UP
			decision = 0.32
			feint_planned = false
			actor.advance(delta, move, defer_contacts)
			return
		if routes and nearest > 1.35 and (nearest > 2.45 or blocked(actor, enemy)):
			var path := routes.get_point_path(cell(actor.position), cell(enemy.position))
			if path.size() > 2:
				var point := path[2]
				var toward := actor.to_local(point)
				move = Vector2(toward.x, toward.z).normalized()
				decision = 0.10
				feint_planned = false
				actor.advance(delta, move, defer_contacts)
				return
		if randf() < 0.22:
			side *= -1
		# Allow room to brake before entering knife range.
		move = Vector2(side * 0.42, clampf((1.12 - nearest) * 1.35, -1, 0.65)).limit_length()
		if feint_planned:
			feint_planned = false
			if actor.request_step(Vector2(side, 0)):
				decision = 0.07
		elif absf(angle) < 0.6 and actor.cut_time < 0 and actor.clash_left <= 0:
			choose_attack(actor, enemy, nearest)
	actor.advance(delta, move, defer_contacts)

func cell(at: Vector3) -> int:
	return routes.get_closest_point(at)

func blocked(actor: CharacterBody3D, enemy: CharacterBody3D, check_ledge := false) -> bool:
	var lift := Vector3.UP * 0.45
	var target := enemy.global_position
	if check_ledge:
		target.y = actor.global_position.y
	var ray := PhysicsRayQueryParameters3D.create(actor.global_position + lift, target + lift, 1)
	return not actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func choose_attack(actor: CharacterBody3D, enemy: CharacterBody3D, distance: float) -> void:
	var threatened: bool = enemy.cut_time >= 0 and enemy.cut_time < enemy.windup + enemy.sweep
	if actor.step_left > 0:
		actor.request_cut()
	elif threatened and actor.step_wait <= 0 and enemy.attack == enemy.Attack.THRUST and distance < 2.4:
		actor.request_step(Vector2(side, 0))
		move = Vector2.ZERO
		decision = 0.19
	elif threatened and distance < 1.32 and enemy.cut_time < enemy.windup * 0.42:
		move = Vector2.ZERO
		decision = actor.WINDUP + actor.SWEEP
		actor.next_cut = actor.Cut.DIAGONAL if enemy.cut_style == enemy.Cut.BACKHAND else actor.Cut.BACKHAND
		actor.request_cut()
	elif threatened and distance < 1.4 and distance > 0.9:
		move = Vector2.DOWN
		decision = 0.15
	elif distance < 0.85 and actor.step_wait <= 0 and threatened:
		actor.request_step(Vector2.DOWN)
		actor.request_cut()
	elif distance <= actor.LIGHT_RANGE:
		if distance <= actor.HEAVY_RANGE and not threatened and (actor.behind(enemy) or enemy.missed() or (enemy.life == 2 and randf() < 0.45)):
			actor.request_cut(true)
			return
		if threatened and actor.step_wait <= 0 and randf() < 0.45:
			actor.request_step(Vector2(side, 0))
		elif not enemy.missed() and actor.step_wait <= 0 and randf() < 0.34:
			feint_planned = true
			decision = 0.08
		actor.request_cut()
	elif distance > 1.8 and distance < 2.45 and (enemy.missed() or randf() < 0.45):
		if actor.request_step(Vector2.UP):
			move = Vector2.ZERO
			decision = actor.step_left
			actor.request_cut()
