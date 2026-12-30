extends "res://scripts/minigames/push/push_arena.gd"

const Route = preload("res://scripts/minigames/street/street_route.gd")

func catalog_game() -> String:
	return "street_crossing"

@export_range(1, 2) var section_count := 2
var FINISH_Z := -37.0
signal runner_hit(actor: CharacterBody3D)
signal race_finished(winning_team: int)
var traffic: Node3D
var finished := false
var winning_team := -1
var hit_protection := {}
var grab_button_held := false
var push_buffer_time := 0.0
@export_range(0.7, 2.0, 0.1) var crash_duration := 1.2
var crashes := {}
signal runner_respawned(actor: CharacterBody3D)

func create_scenery() -> Node3D:
	var scenery := preload("res://scripts/minigames/street/street_scenery.gd").new()
	scenery.section_count = section_count
	return scenery

func create_bot() -> Node:
	return preload("res://scripts/minigames/street/street_bot.gd").new()

func create_camera() -> Camera3D:
	var result := preload("res://scripts/minigames/street/street_camera.gd").new()
	result.finish_z = FINISH_Z
	return result

func crossing_leg(z: float) -> Vector2:
	return Route.crossing_leg(z, section_count)

func create_hud() -> CanvasLayer:
	return preload("res://scripts/minigames/street/street_hud.gd").new()

func _ready() -> void:
	process_physics_priority = -5
	FINISH_Z = Route.finish_z(section_count)
	super._ready()
	for actor in actors:
		actor.view_yaw = 0
		actor.visual.rotation.y = PI
		actor.grab.assisted = true
		actor.grab.windup_duration = 0.06
		actor.grab.cooldown_duration = 2.2
		actor.push_windup = 0.12
		actor.push_recovery = 0.22
		actor.push_cooldown = 1.35
		actor.push_move_scale = 0.90
	if section_count == 1:
		traffic = preload("res://scripts/minigames/street/street_traffic.gd").new()
	else:
		traffic = preload("res://scripts/minigames/street/street_route_traffic.gd").new()
		traffic.section_count = section_count
	traffic.arena = self
	add_child(traffic)
	traffic.actor_hit.connect(on_vehicle_hit)
	traffic.step_completed.connect(check_finish)
	add_runner_markers()
	for actor in actors:
		var crash := preload("res://scripts/minigames/street/street_crash.gd").new()
		crash.actor = actor
		crash.arena = self
		actor.add_child(crash)
		crash.respawn_requested.connect(respawn_runner)
		crashes[actor] = crash

func spawn_at(team: int, slot: int) -> Vector3:
	return Vector3((slot * 2 + team) * 1.2 - (clampi(team_size, 1, 3) * 2 - 1) * 0.6, 0.02, 10.0)

func start() -> void:
	if finished:
		reset_positions()
	super.start()
	for actor in actors:
		if is_crashed(actor):
			actor.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func pause() -> void:
	grab_button_held = false
	push_buffer_time = 0.0
	if not finished:
		super.pause()

func _unhandled_input(event: InputEvent) -> void:
	if has_meta("online"):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			pause()
		elif event.physical_keycode == KEY_R:
			reset_positions()
			start()
	if not running or finished or is_crashed(player):
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			push_buffer_time = 0.14
			if request_street_push(player):
				push_buffer_time = 0.0
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			grab_button_held = event.pressed
			if event.pressed:
				player.grab.request()
			else:
				player.grab.release()
	if event.is_action_pressed("jump"):
		player.jump_buffer = 0.12

func _physics_process(delta: float) -> void:
	if not running:
		return
	for actor in actors:
		hit_protection[actor] = maxf(0, hit_protection.get(actor, 0.0) - delta)
	if has_meta("online") or is_crashed(player):
		return
	var input := Input.get_vector("left", "right", "forward", "back")
	var direction: Vector3 = camera.ground_direction(input)
	if direction.length_squared() > 0.001:
		player.view_yaw = atan2(-direction.x, -direction.z)
	player.move_input = Vector2(0, -direction.length())
	player.wants_sprint = Input.is_action_pressed("sprint")
	player.wants_crouch = Input.is_action_pressed("crouch")
	if push_buffer_time > 0:
		push_buffer_time = maxf(0, push_buffer_time - delta)
		if request_street_push(player):
			push_buffer_time = 0.0
	if grab_button_held and not player.grab.busy() and player.grab.cooldown <= 0:
		player.grab.request()

func find_push_target(source: CharacterBody3D, direction: Vector3, reach := 1.50) -> CharacterBody3D:
	var best: CharacterBody3D
	var score := INF
	for candidate in actors:
		if not candidate.active or candidate.team_id == source.team_id or candidate.protection_time > 0:
			continue
		var offset := candidate.position - source.position
		if absf(offset.y) > 0.9:
			continue
		offset.y = 0
		var distance := offset.length()
		var alignment := direction.dot(offset.normalized())
		if distance < 0.01 or distance > reach or alignment < 0.20 or not has_sight(source, candidate):
			continue
		var candidate_score := distance + (1.0 - alignment) * 0.2
		if candidate_score < score:
			best = candidate
			score = candidate_score
	return best

func request_street_push(source: CharacterBody3D) -> bool:
	var facing := Basis(Vector3.UP, source.view_yaw) * Vector3.FORWARD
	var candidate := find_push_target(source, facing)
	var aim: Vector3 = (candidate.position - source.position) if candidate != null else facing
	return source.request_push(Vector3(aim.x, 0, aim.z))

func resolve_push(source: CharacterBody3D, direction: Vector3) -> void:
	if not running or source not in actors:
		return
	var target := find_push_target(source, direction)
	source.push_pose.set_target(target)
	if target == null:
		source.cooldown = minf(source.cooldown, 0.35)
		return
	var knockdown := knockdown_rng.randf() < knockdown_chance
	var variant := recovery_rng.randi_range(0, 2) if knockdown and vary_knockdown_time else 0
	if target.receive_push(source, direction, knockdown, variant):
		push_landed.emit(source, target)

func find_grab_target(source: CharacterBody3D, direction: Vector3) -> CharacterBody3D:
	var best: CharacterBody3D
	var score := INF
	for candidate in actors:
		if candidate.team_id == source.team_id or not candidate.grab.can_be_held():
			continue
		var offset := candidate.position - source.position
		if absf(offset.y) > 0.45:
			continue
		offset.y = 0
		var distance := offset.length()
		var alignment := direction.dot(offset.normalized())
		if distance > 1.20 or (distance > 0.86 and alignment < 0.0) or not has_sight(source, candidate):
			continue
		var candidate_score := distance + (1.0 - alignment) * 0.12
		if candidate_score < score:
			best = candidate
			score = candidate_score
	return best

func resolve_grab(source: CharacterBody3D, direction: Vector3) -> void:
	if not running or source not in actors or source.grab.is_held() or source.knockdown_time > 0:
		return
	var target := find_grab_target(source, direction)
	# Assistance closes a small gap physically; the hold still needs hand contact.
	if target != null and source.position.distance_to(target.position) <= source.grab.REACH:
		source.grab.attach(target)

func has_sight(source: CharacterBody3D, target: CharacterBody3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(source.global_position + Vector3.UP * 0.8, target.global_position + Vector3.UP * 0.8, 7)
	query.exclude = [source.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == target

func can_vehicle_hit(actor: CharacterBody3D) -> bool:
	return running and actor.active and hit_protection.get(actor, 0.0) <= 0

func is_crashed(actor: CharacterBody3D) -> bool:
	return crashes.has(actor) and crashes[actor].active

func on_vehicle_hit(actor: CharacterBody3D, direction := Vector3.RIGHT, speed := 8.0) -> void:
	if not can_vehicle_hit(actor):
		return
	if actor == player:
		grab_button_held = false
		push_buffer_time = 0.0
	hit_protection[actor] = crash_duration + 1.0
	crashes[actor].begin(direction, speed)
	runner_hit.emit(actor)

func respawn_runner(actor: CharacterBody3D) -> void:
	if not running or finished or not is_crashed(actor):
		return
	crashes[actor].cancel()
	var slot := living_actors(actor.team_id).find(actor)
	actor.reset_at(spawn_at(actor.team_id, slot))
	actor.view_yaw = 0
	actor.visual.rotation.y = PI
	actor.active = true
	hit_protection[actor] = 1.0
	traffic.sync_actor(actor)
	for bot in bots:
		if bot.actor == actor:
			bot.reset_decisions()
	runner_respawned.emit(actor)

func check_finish() -> void:
	if not running or finished:
		return
	var teams := {}
	for actor in actors:
		if not actor.has_meta("vacant") and not is_crashed(actor) and actor.position.z <= FINISH_Z:
			teams[actor.team_id] = true
	if teams.is_empty():
		return
	winning_team = int(teams.keys()[0]) if teams.size() == 1 else -1
	finished = true
	grab_button_held = false
	push_buffer_time = 0.0
	running = false
	for actor in actors:
		actor.grab.interrupt()
		actor.active = false
		actor.velocity = Vector3.ZERO
		if is_crashed(actor):
			actor.animator.speed_scale = 0.0
		else:
			actor.play_clip("Idle")
	hud.show_result(winning_team, player.team_id)
	race_finished.emit(winning_team)

func reset_positions() -> void:
	var dressing := find_child("StreetDressing", true, false)
	if dressing:
		dressing.physics.reset()
	for crash in crashes.values():
		crash.cancel()
	super.reset_positions()
	finished = false
	grab_button_held = false
	push_buffer_time = 0.0
	winning_team = -1
	hit_protection.clear()
	for actor in actors:
		actor.active = running
		actor.view_yaw = 0
		actor.visual.rotation.y = PI
	for bot in bots:
		bot.reset_decisions()
	if is_instance_valid(camera):
		camera.initialized = false
	if is_instance_valid(traffic):
		traffic.reset()

func add_runner_markers() -> void:
	var meshes: Array[TorusMesh] = []
	var markers: Array[MeshInstance3D] = []
	for color in [Color("37b7e0"), Color("e4977e")]:
		var mesh := TorusMesh.new()
		mesh.inner_radius = 0.40
		mesh.outer_radius = 0.45
		mesh.rings = 20
		mesh.ring_segments = 8
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mesh.material = material
		meshes.append(mesh)
	for actor in actors:
		var marker := MeshInstance3D.new()
		marker.name = "RunnerMarker"
		marker.mesh = meshes[actor.team_id]
		marker.position.y = 0.03
		marker.scale.y = 0.1
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		actor.add_child(marker)
		markers.append(marker)
	if not OS.get_cmdline_user_args().has("--no-marker-mask"):
		var mask := preload("res://scripts/minigames/street/street_marker_mask.gd").new()
		mask.name = "RunnerMarkerMask"
		add_child(mask)
		mask.setup(self, markers)
