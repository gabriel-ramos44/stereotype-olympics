extends Node

var actor: CharacterBody3D
var arena: Node3D
var enabled := true
var think_time := 0.6
var target: CharacterBody3D
var prefer_grab := false

func _physics_process(delta: float) -> void:
	if not enabled or not arena.running:
		actor.move_input = Vector2.ZERO
		return
	think_time -= delta
	if think_time <= 0:
		think_time = 0.25
		target = null
		var best := INF
		for candidate in arena.living_actors():
			if candidate.team_id == actor.team_id:
				continue
			var distance := actor.position.distance_squared_to(candidate.position)
			if distance < best:
				best = distance
				target = candidate
	if not is_instance_valid(target):
		return
	if actor.grab.busy():
		actor.move_input = Vector2.ZERO
		return
	var offset: Vector3 = target.position - actor.position
	offset.y = 0
	actor.view_yaw = atan2(-offset.x, -offset.z)
	# Slow approach and a readable pause between attempts; no future-state inspection.
	var stop_distance := 0.75 if prefer_grab else 1.05
	actor.move_input = Vector2(0, -0.55) if offset.length() > stop_distance else Vector2.ZERO
	actor.wants_sprint = false
	if offset.length() < 1.15 and arena.has_sight(actor, target):
		if prefer_grab:
			if offset.length() <= actor.grab.REACH and target.grab.can_be_held() and actor.grab.request():
				prefer_grab = false
		else:
			if actor.request_push():
				prefer_grab = true
