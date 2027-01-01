extends Node3D
## Street crossing rules: roster, input, contact resolution, crashes and the finish.

const Actor = preload("res://scripts/characters/contact/push_actor.gd")
const Route = preload("res://scripts/minigames/street/street_route.gd")
# Visual reach is wider than real contact so the arms start toward a nearby rival.
const GESTURE_REACH := 1.60

signal push_landed(source: CharacterBody3D, target: CharacterBody3D)
signal runner_hit(actor: CharacterBody3D)
signal runner_respawned(actor: CharacterBody3D)
signal runner_arrived(actor: CharacterBody3D, place: int)
signal race_finished(standings: Array[int])

@export_range(1, 3) var team_size := 1
## Online rooms have no teams here. Each runner is its own side, in the player's colour.
@export var free_for_all := false
@export_range(1, 2) var section_count := 2
@export_range(0.0, 1.0, 0.05) var knockdown_chance := 0.20
@export var vary_knockdown_time := true
@export_range(0.7, 2.0, 0.1) var crash_duration := 1.2
var FINISH_Z := -37.0
var knockdown_rng := RandomNumberGenerator.new()
var recovery_rng := RandomNumberGenerator.new()
var actors: Array[CharacterBody3D] = []
var bots: Array[Node] = []
var player: CharacterBody3D
var camera: Camera3D
var hud: CanvasLayer
var traffic: Node3D
const Briefing = preload("res://scripts/ui/match_briefing.gd")
## Instructions shown before the first practice race.
var briefing: Control
var running := false
var bots_enabled := true
var finished := false
## The race goes on until everyone crosses or the time runs out.
@export_range(10.0, 600.0, 1.0) var race_duration := 180.0
var time_left := 0.0
## Runner indexes in crossing order. The final standings add whoever is still on the road.
var arrivals: Array[int] = []
## Seconds taken by each arrival, in the same order.
var finish_times: Array[float] = []
var standings: Array[int] = []
var rest_spots := {}
var watch_delay := 0.0
const WATCH_AFTER := 1.6
## Online names by slot, shown while watching.
var names := {}
## The online room menu keeps the clicks. The cursor is always free here.
var menu_open := false
## Just past the finish line, in front of the parasols that would hide the runners.
const REST_DEPTH := 0.45
var hit_protection := {}
var crashes := {}
var grab_button_held := false
var push_buffer_time := 0.0

func crossing_leg(z: float) -> Vector2:
	return Route.crossing_leg(z, section_count)

func setup_inputs() -> void:
	var bindings := {"left": KEY_A, "right": KEY_D, "forward": KEY_W, "back": KEY_S, "jump": KEY_SPACE, "sprint": KEY_SHIFT, "crouch": KEY_CTRL}
	for action in bindings:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = bindings[action]
		InputMap.action_add_event(action, event)

func add_runner(team: int, slot: int) -> void:
	var index := team if free_for_all else team * team_size + slot
	var actor := Actor.new()
	actor.appearance = preload("res://scripts/characters/character_catalog.gd").for_slot("street_crossing", index)
	actor.name = "Team%dPlayer%d" % [team, slot]
	actor.team_id = team
	actor.is_player = index == int(get_meta("local_slot", 0))
	actor.position = spawn_at(team, slot)
	add_child(actor)
	actors.append(actor)
	actor.grab.arena = self
	actor.grab.contact_requested.connect(resolve_grab)
	actor.push_requested.connect(resolve_push)
	actor.push_started.connect(func(source: CharacterBody3D, direction: Vector3):
		source.push_pose.set_target(find_push_target(source, direction, GESTURE_REACH)))
	if actor.is_player:
		player = actor
	else:
		var bot := preload("res://scripts/minigames/street/street_bot.gd").new()
		bot.actor = actor
		bot.arena = self
		add_child(bot)
		bots.append(bot)

func _ready() -> void:
	process_physics_priority = -5
	FINISH_Z = Route.finish_z(section_count)
	time_left = race_duration
	knockdown_rng.randomize()
	recovery_rng.randomize()
	setup_inputs()
	var scenery := preload("res://scripts/minigames/street/street_scenery.gd").new()
	scenery.section_count = section_count
	add_child(scenery)
	for team in sides():
		for slot in range(1 if free_for_all else clampi(team_size, 1, 3)):
			add_runner(team, slot)
	camera = preload("res://scripts/minigames/street/street_camera.gd").new()
	camera.finish_z = FINISH_Z
	camera.actor = player
	camera.current = true
	add_child(camera)
	hud = preload("res://scripts/minigames/street/street_hud.gd").new()
	add_child(hud)
	hud.ready_requested.connect(start)
	hud.bots_toggled.connect(set_bots_enabled)
	hud.restart_requested.connect(restart)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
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
	if not has_meta("online"):
		briefing = Briefing.attach(self, 4)
		briefing.started.connect(start)

func sides() -> int:
	return clampi(team_size, 1, 3) * 2 if free_for_all else 2

func spawn_at(team: int, slot: int) -> Vector3:
	return Vector3((slot * 2 + team) * 1.2 - (clampi(team_size, 1, 3) * 2 - 1) * 0.6, 0.02, 10.0)

func start() -> void:
	if briefing:
		briefing.close()
	if finished:
		reset_positions()
	running = true
	for actor in actors:
		actor.active = not is_crashed(actor) and actor not in rest_spots
		actor.process_mode = Node.PROCESS_MODE_INHERIT
	hud.show_help(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func restart() -> void:
	reset_positions()
	start()

func pause() -> void:
	grab_button_held = false
	push_buffer_time = 0.0
	if finished:
		return
	running = false
	for actor in actors:
		actor.grab.interrupt()
		actor.active = false
		actor.process_mode = Node.PROCESS_MODE_DISABLED
	hud.show_help(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func set_bots_enabled(value: bool) -> void:
	bots_enabled = value
	for bot in bots:
		bot.enabled = value
		bot.actor.move_input = Vector2.ZERO
		if not value:
			bot.actor.grab.interrupt()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(hud) and not has_meta("online"):
		pause()

func living_actors(team := -1) -> Array[CharacterBody3D]:
	var result: Array[CharacterBody3D] = []
	for actor in actors:
		if is_instance_valid(actor) and not actor.has_meta("vacant") and (team < 0 or actor.team_id == team):
			result.append(actor)
	return result

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not menu_open:
		if event.button_index == MOUSE_BUTTON_LEFT:
			switch_watch(1)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			switch_watch(-1)
	if has_meta("online"):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			pause()
		elif event.physical_keycode == KEY_R:
			restart()
	if not can_control(player):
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
	time_left = maxf(0.0, time_left - delta)
	for index in arrivals:
		rest_at_finish(actors[index], delta)
	if has_meta("online") or not can_control(player):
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
		if not candidate.active or candidate.team_id == source.team_id or candidate.protection_time > 0 or has_arrived(candidate):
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
		if candidate.team_id == source.team_id or has_arrived(candidate) or not candidate.grab.can_be_held():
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
	return running and actor.active and hit_protection.get(actor, 0.0) <= 0 and not has_arrived(actor)

func is_crashed(actor: CharacterBody3D) -> bool:
	return crashes.has(actor) and crashes[actor].active

func has_arrived(actor: CharacterBody3D) -> bool:
	return actors.find(actor) in arrivals

func can_control(actor: CharacterBody3D) -> bool:
	return running and not is_crashed(actor) and not has_arrived(actor)

## Runners the race waits for. Switched off bots do not hold it open.
func competes(actor: CharacterBody3D) -> bool:
	return not actor.has_meta("vacant") and (bots_enabled or not bots.any(func(bot: Node): return bot.actor == actor))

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
	var crossing: Array[int] = []
	for i in actors.size():
		var actor := actors[i]
		if i not in arrivals and not actor.has_meta("vacant") and not is_crashed(actor) and actor.position.z <= FINISH_Z:
			crossing.append(i)
	# Within the same tick, whoever went further crossed first.
	crossing.sort_custom(further_ahead)
	for i in crossing:
		actors[i].grab.interrupt()
		actors[i].move_input = Vector2.ZERO
		arrive(i)
	if time_left <= 0.0 or range(actors.size()).all(func(i: int): return i in arrivals or not competes(actors[i])):
		end_race()

func further_ahead(a: int, b: int) -> bool:
	return actors[a].position.z < actors[b].position.z

## Also called on online replicas, so it only records and presents the arrival.
func arrive(index: int) -> void:
	arrivals.append(index)
	finish_times.append(race_duration - time_left)
	if actors[index] == player:
		grab_button_held = false
		push_buffer_time = 0.0
		watch_delay = WATCH_AFTER
		hud.announce_place(crossed().size())
	runner_arrived.emit(actors[index], arrivals.size())

## Arrivals in order, without whoever left the room afterwards.
func crossed() -> Array[int]:
	return arrivals.filter(func(i: int): return not actors[i].has_meta("vacant"))

## Walk to a free place on the far sidewalk, out of everybody's way.
func rest_at_finish(actor: CharacterBody3D, delta: float) -> void:
	if actor not in rest_spots:
		# Let a jump or a fall end first.
		if actor.knockdown_time > 0 or not actor.is_on_floor():
			return
		rest_spots[actor] = free_spot(actor.position.x)
		actor.active = false
		actor.velocity = Vector3.ZERO
		actor.collision_layer = 0
		actor.action_time = 0.0
		actor.release_time = -1.0
		actor.stagger_time = 0.0
		actor.push_pose.clear()
	var spot: Vector2 = rest_spots[actor]
	var offset := spot - Vector2(actor.position.x, actor.position.z)
	var walking := offset.length() > 0.02
	var facing := offset if walking else Vector2(camera.OFFSET.x, camera.OFFSET.z)
	actor.visual.rotation.y = lerp_angle(actor.visual.rotation.y, atan2(facing.x, facing.y), 1.0 - exp(-10.0 * delta))
	var step := offset.limit_length(2.8 * delta)
	actor.position += Vector3(step.x, 0, step.y)
	actor.play_clip("Walk Forward" if walking else "Idle")

func free_spot(x: float) -> Vector2:
	for i in 24:
		var candidate := x + ceili(i * 0.5) * (1.1 if i % 2 else -1.1)
		if absf(candidate) <= 17.0 and rest_spots.values().all(func(spot: Vector2): return absf(spot.x - candidate) >= 1.0):
			return Vector2(candidate, FINISH_Z - REST_DEPTH)
	return Vector2(clampf(x, -17.0, 17.0), FINISH_Z - REST_DEPTH)

func end_race() -> void:
	var remaining: Array[int] = []
	for i in actors.size():
		if i not in arrivals and competes(actors[i]):
			remaining.append(i)
	remaining.sort_custom(further_ahead)
	standings = crossed() + remaining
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
	show_standings()
	race_finished.emit(standings)

func match_report() -> Array:
	var report := []
	for i in actors.size():
		if actors[i].has_meta("vacant"):
			continue
		var place := arrivals.find(i)
		if place >= 0:
			report.append({"slot": i, "order": [1, -place], "value": finish_times[place], "share": 1.0})
		elif competes(actors[i]):
			report.append({"slot": i, "order": [0, -actors[i].position.z], "value": -1, "share": 0.5})
	return report

func match_state() -> Dictionary:
	return {"time": time_left, "arrivals": arrivals, "times": finish_times, "standings": standings}

func apply_match_state(state: Dictionary) -> void:
	time_left = state.time
	for index: int in state.arrivals.slice(arrivals.size()):
		arrive(index)
	finish_times.assign(state.times)
	standings.assign(state.standings)

func finish_replica() -> void:
	finished = true
	running = false
	show_standings()

func show_standings() -> void:
	var index := actors.find(player)
	hud.show_result(standings.find(index) + 1, index in arrivals, crossed().size() == standings.size())

func _process(delta: float) -> void:
	if not running:
		return
	hud.clock.refresh(0.0, time_left, race_duration)
	if not has_arrived(player):
		return
	# After crossing, watch the leader among those still racing.
	watch_delay -= delta
	if watch_delay > 0 or (competes(camera.actor) and not has_arrived(camera.actor)):
		return
	var next: CharacterBody3D
	for actor in actors:
		if competes(actor) and not has_arrived(actor) and (next == null or actor.position.z < next.position.z):
			next = actor
	if next != null:
		watch(next, 2.5)

func watch(actor: CharacterBody3D, speed: float) -> void:
	camera.actor = actor
	camera.follow_speed = speed
	actors.map(refresh_marker)
	hud.caption.present(names.get(actors.find(actor), ""), actors.find(actor))

## The next or the previous runner still racing, once the local player has crossed.
func switch_watch(step: int) -> void:
	# The first moment stays on the arrival, so a late push does not skip it.
	if not running or not has_arrived(player) or camera.actor == player:
		return
	var racing := actors.filter(func(actor: CharacterBody3D): return competes(actor) and not has_arrived(actor))
	if racing.is_empty():
		return
	var at := racing.find(camera.actor)
	if at < 0 and step < 0:
		at = 0
	var next: CharacterBody3D = racing[posmod(at + step, racing.size())]
	if next != camera.actor:
		watch(next, 5.0)

func reset_positions() -> void:
	var dressing := find_child("StreetDressing", true, false)
	if dressing:
		dressing.physics.reset()
	for crash in crashes.values():
		crash.cancel()
	for team in sides():
		var members := living_actors(team)
		for slot in members.size():
			members[slot].reset_at(spawn_at(team, slot))
	finished = false
	grab_button_held = false
	push_buffer_time = 0.0
	time_left = race_duration
	arrivals.clear()
	finish_times.clear()
	standings.clear()
	rest_spots.clear()
	hit_protection.clear()
	for actor in actors:
		actor.active = running
		actor.view_yaw = 0
		actor.visual.rotation.y = PI
	for bot in bots:
		bot.prefer_grab = false
		bot.reset_decisions()
	if is_instance_valid(camera):
		camera.initialized = false
		camera.actor = player
		camera.follow_speed = 8.0
		actors.map(refresh_marker)
		hud.caption.present("")
	if is_instance_valid(traffic):
		traffic.reset()

## Only whoever the camera follows has a ring: the local runner, then the one being watched.
func refresh_marker(actor: CharacterBody3D) -> void:
	actor.get_node("RunnerMarker").visible = actor == camera.actor and not actor.push_pose.crash_fall

func add_runner_markers() -> void:
	var meshes: Array[TorusMesh] = []
	var markers: Array[MeshInstance3D] = []
	var colors: Array = preload("res://scripts/minigames/japan_subway/subway_ticket.gd").RINGS if free_for_all else [Color("37b7e0"), Color("e4977e")]
	for color in colors:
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
		refresh_marker(actor)
	if not OS.get_cmdline_user_args().has("--no-marker-mask"):
		var mask := preload("res://scripts/minigames/street/street_marker_mask.gd").new()
		mask.name = "RunnerMarkerMask"
		add_child(mask)
		mask.setup(self, markers)
