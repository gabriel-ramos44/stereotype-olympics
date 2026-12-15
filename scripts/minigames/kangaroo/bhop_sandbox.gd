extends Node3D

const Actor = preload("res://scripts/minigames/kangaroo/bhop_actor.gd")
@export_range(1, 3) var team_size := 1
@export var physics_tick_rate := 100
@export var capture_mouse := true
@export var show_riders := true
@export var spawn_marker: NodePath
@export var fall_height := -15.0
@export var initial_yaw := 0.0
@export var movement_settings: Resource
var spawn_origin := Vector3(0, 0.02, 0)
var actors: Array[CharacterBody3D] = []
var player: CharacterBody3D
var camera: Camera3D
var yaw := 0.0
var pitch := -0.12
var previous_tick_rate := 60

func _ready() -> void:
	previous_tick_rate = Engine.physics_ticks_per_second
	Engine.physics_ticks_per_second = physics_tick_rate
	var marker := get_node_or_null(spawn_marker) as Node3D
	if marker != null:
		spawn_origin = marker.position if marker.get_parent() == self else to_local(marker.global_position)
	yaw = initial_yaw
	for team in 2:
		for index in team_size:
			var actor := Actor.new()
			actor.is_player = team == 0 and index == 0
			actor.team_id = team
			if movement_settings != null:
				actor.settings = movement_settings
			add_child(actor)
			actor.position = spawn_origin + Vector3(index * 3.0 + team * 12.0, 0, 0)
			actor.view_yaw = yaw
			actors.append(actor)
			if actor.is_player:
				player = actor
			if show_riders:
				actor.visual = preload("res://scripts/minigames/kangaroo/kangaroo_visual.gd").new()
				actor.add_child(actor.visual)
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 90
	camera.far = 600
	add_child(camera)
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	Engine.physics_ticks_per_second = previous_tick_rate
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.002
		pitch = clampf(pitch - event.relative.y * 0.002, -1.2, 1.0)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if event.physical_keycode == KEY_R:
			reset()
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(_delta: float) -> void:
	if capture_mouse:
		var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		player.move_input = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))) if captured else Vector2.ZERO
		player.jump_held = captured and Input.is_physical_key_pressed(KEY_SPACE)
		player.view_yaw = yaw
	for actor in actors:
		if actor.position.y < fall_height:
			actor.reset_at(spawn_origin)

func _process(_delta: float) -> void:
	var pivot := player.global_position + Vector3.UP * 1.65
	var offset := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(0, 0.4, 4.5)
	var query := PhysicsRayQueryParameters3D.create(pivot, pivot + offset, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	camera.global_position = hit.position + hit.normal * 0.15 if not hit.is_empty() else pivot + offset
	camera.look_at(pivot)

func reset() -> void:
	yaw = initial_yaw
	pitch = -0.12
	for i in actors.size():
		actors[i].reset_at(spawn_origin + Vector3(i * 3.0, 0, 0))
