extends Node3D

const Actor = preload("res://scripts/actor.gd")
const Projectile = preload("res://scripts/projectile.gd")
signal round_ended(won: bool)
var environment_builder: Node3D
var effects: Node3D
var player: CharacterBody3D
var opponent: CharacterBody3D
var camera: Camera3D
@export_range(0.0, 1.0) var hit_shake_strength := 0.65
var shake_remaining := 0.0
var camera_height := 1.65
var yaw := -PI / 2.0
var pitch := -0.12
var charge := 0.0
var charging := false
var cooldown := 0.0
var finished := false
var message: String = tr("Hold the left mouse button and release to throw.")
var pickups: Array[Area3D] = []
var hud: CanvasLayer


func _ready() -> void:
	setup_inputs()
	environment_builder = preload("res://scenes/courtyard_blockout.tscn").instantiate()
	add_child(environment_builder)
	effects = preload("res://scripts/impact_effect.gd").new()
	add_child(effects)
	player = Actor.new()
	player.name = "Player"
	player.is_player = true
	player.arena = self
	player.position = environment_builder.get_spawn(0, 1)
	add_child(player)
	connect_actor(player)
	opponent = Actor.new()
	opponent.name = "Opponent"
	opponent.arena = self
	opponent.position = environment_builder.get_spawn(1, 1)
	add_child(opponent)
	connect_actor(opponent)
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
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			charging = false
		if event.physical_keycode == KEY_R:
			get_tree().reload_current_scene()
	if finished:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.003
		pitch = clampf(pitch - event.relative.y * 0.003, -0.65, 0.6)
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

func throw_velocity() -> Vector3:
	# Always starts upward; charge changes both range and height.
	var elevation := clampf(0.38 + pitch, 0.14, 1.1)
	var direction := Vector3(-sin(yaw) * cos(elevation), sin(elevation), -cos(yaw) * cos(elevation))
	return direction * lerpf(9.0, 23.0, charge)

func _physics_process(delta: float) -> void:
	cooldown = maxf(0, cooldown - delta)
	if charging:
		charge = minf(1.0, charge + delta / 1.15)
	var target_height := 1.15 if player.body_shape.shape.height < 1.0 else 1.65
	camera_height = lerpf(camera_height, target_height, 1.0 - exp(-10.0 * delta))
	var pivot := player.position + Vector3.UP * camera_height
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

func impact(point: Vector3, normal := Vector3.UP) -> void:
	effects.play(point, normal)

func end_round(won: bool) -> void:
	finished = true
	charging = false
	player.finish_round(won)
	opponent.finish_round(not won)
	message = tr("VICTORY!  •  R to play again") if won else tr("ROUND OVER  •  R to try again")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	round_ended.emit(won)

func block(at: Vector3, size: Vector3, color: Color, solid := true) -> void:
	environment_builder.block(at, size, color, solid)

func build_hud() -> void:
	hud = preload("res://scripts/ui/match_hud.gd").new()
	hud.arena = self
	add_child(hud)

func connect_actor(actor: CharacterBody3D) -> void:
	actor.throw_released.connect(func(origin: Vector3, initial: Vector3): spawn_projectile(origin, initial, actor))
	actor.throw_blocked.connect(impact)
	actor.defeated.connect(func(): end_round(not actor.is_player))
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
