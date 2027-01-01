extends Node3D

const Actor = preload("res://scripts/actor.gd")
const Projectile = preload("res://scripts/projectile.gd")
const Championship = preload("res://scripts/multiplayer/championship.gd")
const Settings = preload("res://scripts/settings.gd")
const HEART_POINTS := 1
const ELIMINATION_POINTS := 1
const LAST_STANDING_POINTS := 2
const WATCH_AFTER := 1.6
const WATCH_TRAVEL := 0.9
signal round_ended(won: bool)
signal watching_changed(actor: CharacterBody3D)
signal impact_occurred(point: Vector3, normal: Vector3, target: Object)
signal pause_changed(value: bool)
var match_paused := false
@export_range(0, 5) var countdown_seconds := 3
@export_range(10, 600) var round_duration := 240
var countdown_left := 0.0
var time_left := 0.0
var clock_replica := false
var environment_builder: Node3D
var effects: Node3D
@export_range(1, 6) var participant_count := 6
var actors: Array[CharacterBody3D] = []
## Both by actor index. Survival counts seconds and is -1 while still standing.
var scores: Array[int] = []
var survival: Array[float] = []
## By actor index: who took the last heart, or -1.
var beaten_by: Array[int] = []
## Online names by slot, shown while watching.
var names := {}
var player: CharacterBody3D
var opponent: CharacterBody3D
var camera: Camera3D
## The local player, or a living opponent after the elimination.
var watched: CharacterBody3D
var watch_delay := WATCH_AFTER
var watch_travel := 0.0
var watch_from := Vector3.ZERO
@export_range(0.0, 1.0) var hit_shake_strength := 0.65
var shake_remaining := 0.0
var camera_height := 1.65
var yaw := -PI / 2.0
var pitch := -0.12
var charge := 0.0:
	set(value):
		var previous := effort_level(charge)
		charge = value
		var level := effort_level(value)
		if charging and previous != level and is_instance_valid(player):
			player.effort_changed.emit(level)
var charging := false:
	set(value):
		if charging != value:
			charging = value
			if is_instance_valid(player):
				player.focus_changed.emit(value or player.throw_delay >= 0)
var cooldown := 0.0
var finished := false
var message: String = tr("Hold the left mouse button and release to throw.")
var pickups: Array[Area3D] = []
var hud: CanvasLayer


func _ready() -> void:
	countdown_left = countdown_seconds
	time_left = round_duration
	participant_count = clampi(participant_count, 1, 6)
	var local_slot := clampi(int(get_meta("local_slot", 0)), 0, participant_count - 1)
	setup_inputs()
	environment_builder = preload("res://scenes/courtyard_blockout.tscn").instantiate()
	add_child(environment_builder)
	effects = preload("res://scripts/impact_effect.gd").new()
	add_child(effects)
	for index in range(participant_count):
		var actor := Actor.new()
		actor.appearance = preload("res://scripts/characters/character_catalog.gd").for_slot("india", index)
		actor.name = "Participant%d" % (index + 1)
		actor.team_id = index
		actor.is_player = index == local_slot
		actor.arena = self
		actor.position = environment_builder.get_spawn(index)
		actors.append(actor)
		scores.append(0)
		survival.append(-1.0)
		beaten_by.append(-1)
		add_child(actor)
		var facing: float = environment_builder.get_spawn_yaw(index)
		actor.visual.rotation.y = wrapf(facing + PI, -PI, PI)
		environment_builder.light_actor(actor.skeleton, actor.face.material)
		connect_actor(actor)
		if actor.is_player:
			player = actor
			yaw = facing
		elif opponent == null:
			opponent = actor # Compatibility alias for duel tests only.
	watched = player
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 72
	add_child(camera)
	for at in environment_builder.get_ammo_positions().slice(0, 3):
		var pickup := preload("res://scripts/ammo_pickup.gd").new()
		pickup.arena = self
		pickup.dynamic_spawn = true
		pickup.position = at
		add_child(pickup)
		pickups.append(pickup)
	var director := preload("res://scripts/ammo_director.gd").new()
	director.name = "AmmoDirector"
	director.arena = self
	director.process_physics_priority = -1
	add_child(director)
	build_hud()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	preload("res://scripts/ui/match_briefing.gd").offer(self, 1)

func setup_inputs() -> void:
	var bindings := {"left": KEY_A, "right": KEY_D, "forward": KEY_W, "back": KEY_S, "jump": KEY_SPACE, "restart": KEY_R, "sprint": KEY_SHIFT, "crouch": KEY_CTRL, "dodge_left": KEY_Q, "dodge_right": KEY_E, "roll": KEY_ALT}
	for action in bindings:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = bindings[action]
		InputMap.action_add_event(action, event)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and player.health <= 0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_LEFT:
			switch_watch(1)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			switch_watch(-1)
	if has_meta("online"):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			set_match_paused(not match_paused)
			return
		if event.physical_keycode == KEY_R:
			get_tree().reload_current_scene()
	if finished or countdown_left > 0:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var turn: Vector2 = event.relative * 0.003 * Settings.mouse_speed
		yaw -= turn.x
		pitch = clampf(pitch - turn.y, -0.65, 0.6)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			if event.pressed:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.pressed and cooldown <= 0 and player.can_throw():
			charging = true
			charge = 0.0
		elif not event.pressed and charging:
			launch(throw_velocity(), player)
			charging = false
			cooldown = 0.95

func set_match_paused(value: bool) -> void:
	if finished or match_paused == value:
		return
	match_paused = value
	charging = false
	get_tree().paused = value
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED
	pause_changed.emit(value)

func throw_velocity() -> Vector3:
	# Always starts upward; charge changes both range and height.
	var elevation := clampf(0.38 + pitch, 0.14, 1.1)
	var direction := Vector3(-sin(yaw) * cos(elevation), sin(elevation), -cos(yaw) * cos(elevation))
	return direction * lerpf(9.0, 23.0, charge)

func _physics_process(delta: float) -> void:
	if not finished and not clock_replica:
		if countdown_left > 0:
			countdown_left = maxf(0, countdown_left - delta)
		else:
			time_left = maxf(0, time_left - delta)
			if time_left <= 0:
				end_round()
	if not has_meta("online"):
		advance_charge(delta)
	update_camera(delta)

func effort_level(amount: float) -> int:
	return int(amount >= 0.55) + int(amount >= 0.90)

func advance_charge(delta: float) -> void:
	cooldown = maxf(0, cooldown - delta)
	if charging:
		charge = minf(1.0, charge + delta / 1.15)

## Polls health because online replicas do not emit the defeat.
func update_watched(delta: float) -> void:
	watch_travel = maxf(0, watch_travel - delta / WATCH_TRAVEL)
	if watched.health > 0 or finished:
		watch_delay = WATCH_AFTER
		return
	watch_delay -= delta
	if watch_delay > 0:
		return
	# Whoever won that fight, or the closest one left.
	var winner := beaten_by[actors.find(watched)]
	var next: CharacterBody3D = actors[winner] if winner >= 0 and actors[winner].health > 0 else null
	for actor in living_actors() if next == null else []:
		if next == null or watched.position.distance_squared_to(actor.position) < watched.position.distance_squared_to(next.position):
			next = actor
	if next == null:
		return
	watch_from = watched.position
	watch_travel = 1.0
	watched = next
	watching_changed.emit(next)

## The next or the previous rival still alive, once the local player is out.
func switch_watch(step: int) -> void:
	var alive := living_actors()
	# The first moment stays on the fall, so a late throw does not skip it.
	if finished or player.health > 0 or alive.is_empty() or watched == player:
		return
	var at := alive.find(watched)
	if at < 0 and step < 0:
		at = 0
	var next := alive[posmod(at + step, alive.size())]
	if next == watched:
		return
	watched = next
	watch_travel = 0.0
	watching_changed.emit(next)

func update_camera(delta: float) -> void:
	update_watched(delta)
	var target_height := 1.15 if watched.body_shape.shape.height < 1.0 else 1.65
	camera_height = lerpf(camera_height, target_height, 1.0 - exp(-10.0 * delta))
	var pivot := watched.position.lerp(watch_from, smoothstep(0.0, 1.0, watch_travel)) + Vector3.UP * camera_height
	var camera_basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	var desired := pivot + camera_basis * Vector3(0.75, 1.0, 4.8)
	var query := PhysicsRayQueryParameters3D.create(pivot, desired, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	camera.position = hit.position + hit.normal * 0.2 if not hit.is_empty() else desired
	camera.rotation = Vector3(pitch, yaw, 0)
	shake_remaining = maxf(0, shake_remaining - delta)
	if shake_remaining > 0:
		var envelope := pow(shake_remaining / 0.24, 2) * hit_shake_strength
		var phase := (0.24 - shake_remaining) * 70.0
		camera.rotation.x += sin(phase) * 0.012 * envelope
		camera.rotation.z = sin(phase * 1.3) * 0.018 * envelope

func trigger_head_shake() -> void:
	shake_remaining = 0.24

func launch(initial: Vector3, owner_actor: Node3D) -> void:
	if finished:
		return
	owner_actor.begin_throw(initial)

func spawn_projectile(origin: Vector3, initial: Vector3, owner_actor: Node3D) -> void:
	if finished:
		return
	var projectile := Projectile.new()
	projectile.position = origin
	projectile.flight_velocity = initial
	projectile.thrower = owner_actor
	projectile.impacted.connect(impact)
	add_child(projectile)

func impact(point: Vector3, normal: Vector3, target: Object) -> void:
	effects.play(point, normal, target)
	impact_occurred.emit(point, normal, target)

func end_round() -> void:
	if finished:
		return
	finished = true
	charging = false
	var results: Array = Championship.placed(match_report())
	var won := false
	for entry in results:
		# Nobody wins a round in which nobody scored.
		var first: bool = entry.place == 1 and entry.value > 0
		actors[entry.slot].finish_round(first)
		if actors[entry.slot] == player:
			won = first
	message = tr("VICTORY!  •  R to play again") if won else tr("ROUND OVER  •  R to try again")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	round_ended.emit(won)

func match_report() -> Array:
	var report := []
	for i in actors.size():
		if not actors[i].has_meta("vacant"):
			report.append({"slot": i, "order": [scores[i], survival[i] if survival[i] >= 0 else float(round_duration)], "value": scores[i], "share": 1.0 if scores[i] > 0 else 0.0})
	return report

func match_state() -> Dictionary:
	return {"scores": scores.duplicate(), "survival": survival.duplicate(), "beaten_by": beaten_by.duplicate()}

func apply_match_state(state: Dictionary) -> void:
	scores.assign(state.scores)
	survival.assign(state.survival)
	beaten_by.assign(state.beaten_by)

func finish_replica() -> void:
	end_round()

func block(at: Vector3, size: Vector3, color: Color, solid := true) -> void:
	environment_builder.block(at, size, color, solid)

func build_hud() -> void:
	hud = preload("res://scripts/india_hud.gd").new()
	hud.arena = self
	add_child(hud)

func connect_actor(actor: CharacterBody3D) -> void:
	actor.throw_released.connect(func(origin: Vector3, initial: Vector3): spawn_projectile(origin, initial, actor))
	actor.throw_blocked.connect(impact.bind(Vector3.UP, null))
	actor.damaged.connect(func(source: CharacterBody3D): on_actor_damaged(actor, source))
	actor.defeated.connect(func(): on_actor_defeated(actor))
	if actor.is_player:
		actor.hit_received.connect(func(head_hit: bool):
			if head_hit:
				trigger_head_shake())

func nearest_ammo(origin: Vector3) -> Node3D:
	var best: Node3D
	var distance := INF
	for pickup in pickups:
		var candidate := origin.distance_squared_to(pickup.position)
		if pickup.cooldown <= 0 and pickup.was_available and candidate < distance:
			best = pickup
			distance = candidate
	return best

func living_actors() -> Array[CharacterBody3D]:
	var result: Array[CharacterBody3D] = []
	for actor in actors:
		if is_instance_valid(actor) and actor.health > 0 and not actor.has_meta("vacant"):
			result.append(actor)
	return result

func on_actor_damaged(actor: CharacterBody3D, source: CharacterBody3D) -> void:
	if source == null or source == actor:
		return
	if actor.health == 0:
		beaten_by[actors.find(actor)] = actors.find(source)
	scores[actors.find(source)] += HEART_POINTS + (ELIMINATION_POINTS if actor.health == 0 else 0)

func on_actor_defeated(actor: CharacterBody3D) -> void:
	survival[actors.find(actor)] = round_duration - time_left
	if actor == player:
		charging = false
	check_standing()

func check_standing() -> void:
	if finished:
		return
	var standing := living_actors()
	if standing.size() == 1:
		scores[actors.find(standing[0])] += LAST_STANDING_POINTS
	if standing.size() <= 1:
		end_round()

func has_sight(actor: CharacterBody3D, target: CharacterBody3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(actor.position + Vector3.UP, target.position + Vector3.UP, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func select_target(actor: CharacterBody3D, current: CharacterBody3D = null) -> CharacterBody3D:
	var best: CharacterBody3D
	var best_score := INF
	for candidate in living_actors():
		if candidate == actor:
			continue
		var score := actor.position.distance_squared_to(candidate.position)
		if not has_sight(actor, candidate):
			score += 1000
		# Spread the bots instead of sending all of them after one participant.
		for rival in actors:
			if rival != actor and rival.health > 0 and rival.ai_controller.target_actor == candidate:
				score *= 1.5
		if candidate == current:
			score *= 0.85
		if score < best_score:
			best = candidate
			best_score = score
	return best
