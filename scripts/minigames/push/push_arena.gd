extends Node3D

const Actor = preload("res://scripts/minigames/push/push_actor.gd")
const REACH := 1.30
const FACING_DOT := 0.90
signal push_landed(source: CharacterBody3D, target: CharacterBody3D)

@export_range(1, 3) var team_size := 1
@export_range(0.0, 1.0, 0.05) var knockdown_chance := 0.20
@export var vary_knockdown_time := true
var knockdown_rng := RandomNumberGenerator.new()
var recovery_rng := RandomNumberGenerator.new()
var actors: Array[CharacterBody3D] = []
var bots: Array[Node] = []
var player: CharacterBody3D
var camera: Camera3D
var hud: CanvasLayer
var running := false
var bots_enabled := true

func _ready() -> void:
	knockdown_rng.randomize()
	recovery_rng.randomize()
	setup_inputs()
	add_child(create_scenery())
	for team in range(2):
		for slot in range(clampi(team_size, 1, 3)):
			var actor := Actor.new()
			actor.appearance = preload("res://scripts/characters/character_catalog.gd").for_slot(catalog_game(), team * team_size + slot)
			actor.name = "Team%dPlayer%d" % [team, slot]
			actor.team_id = team
			actor.is_player = team * team_size + slot == int(get_meta("local_slot", 0))
			actor.position = spawn_at(team, slot)
			actor.view_yaw = 0.0 if team == 0 else PI
			add_child(actor)
			actor.visual.rotation.y = actor.view_yaw + PI
			actors.append(actor)
			actor.grab.arena = self
			actor.grab.contact_requested.connect(resolve_grab)
			actor.push_requested.connect(resolve_push)
			actor.push_started.connect(func(source: CharacterBody3D, direction: Vector3):
				source.push_pose.set_target(find_push_target(source, direction, REACH + 0.3)))
			if actor.is_player:
				player = actor
			else:
				var bot := create_bot()
				bot.actor = actor
				bot.arena = self
				add_child(bot)
				bots.append(bot)
	camera = create_camera()
	camera.actor = player
	camera.current = true
	camera.fov = 72
	add_child(camera)
	hud = create_hud()
	add_child(hud)
	hud.ready_requested.connect(start)
	hud.bots_toggled.connect(set_bots_enabled)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func create_scenery() -> Node3D:
	return preload("res://scripts/minigames/push/push_scenery.gd").new()

func catalog_game() -> String:
	return "push"

func create_bot() -> Node:
	return preload("res://scripts/minigames/push/push_bot.gd").new()

func create_camera() -> Camera3D:
	return preload("res://scripts/minigames/push/push_camera.gd").new()

func create_hud() -> CanvasLayer:
	return preload("res://scripts/minigames/push/push_hud.gd").new()

func setup_inputs() -> void:
	var bindings := {"left": KEY_A, "right": KEY_D, "forward": KEY_W, "back": KEY_S, "jump": KEY_SPACE, "sprint": KEY_SHIFT, "crouch": KEY_CTRL}
	for action in bindings:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var event := InputEventKey.new()
		event.physical_keycode = bindings[action]
		InputMap.action_add_event(action, event)

func start() -> void:
	running = true
	for actor in actors:
		actor.active = true
		actor.process_mode = Node.PROCESS_MODE_INHERIT
	hud.show_help(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func pause() -> void:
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

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			pause()
		elif event.physical_keycode == KEY_R:
			reset_positions()
	if not running or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		camera.look(event.relative)
		player.view_yaw = camera.yaw
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		player.request_push()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			player.grab.request()
		else:
			player.grab.release()
	if event.is_action_pressed("jump"):
		player.jump_buffer = 0.12

func _physics_process(_delta: float) -> void:
	if not running:
		return
	player.view_yaw = camera.yaw
	player.move_input = Input.get_vector("left", "right", "forward", "back")
	player.wants_sprint = Input.is_action_pressed("sprint")
	player.wants_crouch = Input.is_action_pressed("crouch")

func living_actors(team := -1) -> Array[CharacterBody3D]:
	var result: Array[CharacterBody3D] = []
	for actor in actors:
		if is_instance_valid(actor) and not actor.has_meta("vacant") and (team < 0 or actor.team_id == team):
			result.append(actor)
	return result

func has_sight(source: CharacterBody3D, target: CharacterBody3D) -> bool:
	var query := PhysicsRayQueryParameters3D.create(source.global_position + Vector3.UP * 0.8, target.global_position + Vector3.UP * 0.8, 3)
	query.exclude = [source.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == target

func resolve_push(source: CharacterBody3D, direction: Vector3) -> void:
	if not running or source not in actors:
		return
	var target := find_push_target(source, direction)
	source.push_pose.set_target(target)
	if target == null:
		return
	var knockdown := knockdown_rng.randf() < knockdown_chance
	var variant := recovery_rng.randi_range(0, 2) if knockdown and vary_knockdown_time else 0
	if target.receive_push(source, direction, knockdown, variant):
		push_landed.emit(source, target)

func find_push_target(source: CharacterBody3D, direction: Vector3, reach := REACH) -> CharacterBody3D:
	var target: CharacterBody3D
	var nearest := reach
	for candidate in living_actors():
		if candidate.team_id == source.team_id or candidate.protection_time > 0:
			continue
		var offset := candidate.global_position - source.global_position
		if absf(offset.y) > 0.9:
			continue
		offset.y = 0
		var distance := offset.length()
		if distance < 0.01 or distance > nearest or direction.dot(offset / distance) < FACING_DOT:
			continue
		if has_sight(source, candidate):
			target = candidate
			nearest = distance
	return target

func find_grab_target(source: CharacterBody3D, direction: Vector3) -> CharacterBody3D:
	var target: CharacterBody3D
	var nearest: float = source.grab.REACH
	for candidate in living_actors():
		if candidate.team_id == source.team_id or not candidate.grab.can_be_held():
			continue
		var offset := candidate.global_position - source.global_position
		if absf(offset.y) > 0.45:
			continue
		offset.y = 0
		var distance := offset.length()
		if distance < 0.01 or distance > nearest or direction.dot(offset / distance) < 0.88 or not has_sight(source, candidate):
			continue
		target = candidate
		nearest = distance
	return target

func resolve_grab(source: CharacterBody3D, direction: Vector3) -> void:
	if not running or source not in actors or source.grab.is_held() or source.knockdown_time > 0:
		return
	var target := find_grab_target(source, direction)
	if target != null:
		source.grab.attach(target)

func spawn_at(team: int, slot: int) -> Vector3:
	return Vector3(slot * 2.0, 0.02, 2.0 if team == 0 else -2.0)

func reset_positions() -> void:
	for team in range(2):
		var members := living_actors(team)
		for slot in members.size():
			members[slot].reset_at(spawn_at(team, slot))
			members[slot].view_yaw = 0.0 if team == 0 else PI
			members[slot].visual.rotation.y = members[slot].view_yaw + PI
	for bot in bots:
		bot.think_time = 0.6
		bot.prefer_grab = false
	camera.yaw = 0.0
	camera.pitch = -0.16
