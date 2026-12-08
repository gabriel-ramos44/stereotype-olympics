extends RefCounted

var ai_decision_time := 0.0
var ai_evade_time := 0.0
var ai_evade_checked := false
var ai_goal := Vector3.ZERO
var attack_timer := 3.0

func tick(actor: CharacterBody3D, delta: float) -> Vector3:
	var desired := Vector3.ZERO
	ai_decision_time -= delta
	ai_evade_time = maxf(0, ai_evade_time - delta)
	if not actor.arena.charging:
		ai_evade_checked = false
	if actor.arena.charging and actor.arena.charge > 0.45 and not ai_evade_checked:
		ai_evade_checked = true
		if ai_evade_time <= 0 and actor.mobility_cooldown <= 0 and actor.can_act() and actor.is_on_floor() and randf() < 0.35:
			ai_evade_time = 5.0
			var side := -1.0 if randf() < 0.5 else 1.0
			actor.start_mobility("Dodge Left" if side < 0 else "Dodge Right", Basis(Vector3.UP, actor.visual.rotation.y - PI) * Vector3(side, 0, 0), 0.38)
			return Vector3.ZERO
	if ai_decision_time <= 0 or actor.position.distance_to(ai_goal) < 0.8 or actor.is_on_wall():
		ai_decision_time = randf_range(1.2, 2.4)
		var away: Vector3 = (actor.position - actor.arena.player.position).normalized()
		if away.length() < 0.1:
			away = Vector3.FORWARD
		var distance := randf_range(7.5, 13.0)
		ai_goal = actor.arena.player.position + away.rotated(Vector3.UP, randf_range(-0.7, 0.7)) * distance
		ai_goal.x = clampf(ai_goal.x, -8.0, 8.0)
		ai_goal.z = clampf(ai_goal.z, -13.0, 13.0)
	if actor.ammo <= 1:
		var supply: Node3D = actor.arena.nearest_ammo(actor.position)
		if supply != null:
			ai_goal = supply.position
	desired = ((ai_goal - actor.position) * 1.6).limit_length(3.6)
	desired.y = 0
	desired = steer_around_cover(actor, desired)
	attack_timer -= delta
	if attack_timer <= 0 and actor.can_throw():
		attack_timer = randf_range(2.4, 3.8)
		var origin: Vector3 = actor.get_throw_origin()
		var target: Vector3 = actor.arena.player.position + Vector3.UP * 0.8
		var sight := PhysicsRayQueryParameters3D.create(origin, target, 1)
		if actor.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			target += Vector3(randf_range(-0.5, 0.5), 0, randf_range(-0.5, 0.5))
			var flight_time := clampf(origin.distance_to(target) / randf_range(9.0, 12.0), 0.75, 1.8)
			actor.begin_targeted_throw(target, flight_time)
	return desired

func steer_around_cover(actor: CharacterBody3D, desired: Vector3) -> Vector3:
	if desired.length() < 0.1:
		return desired
	var origin := actor.position + Vector3.UP * 0.6
	var query := PhysicsRayQueryParameters3D.create(origin, origin + desired.normalized() * 1.4, 1)
	if actor.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return desired
	var best := Vector3.ZERO
	var best_distance := INF
	for side in [-1.0, 1.0]:
		var alternative := desired.rotated(Vector3.UP, side * PI * 0.4)
		query.to = origin + alternative.normalized() * 1.4
		if actor.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			var distance := (actor.position + alternative).distance_squared_to(ai_goal)
			if distance < best_distance:
				best = alternative
				best_distance = distance
	return best
