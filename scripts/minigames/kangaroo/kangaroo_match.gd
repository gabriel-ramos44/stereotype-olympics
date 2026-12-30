extends Node3D

const Actor = preload("res://scripts/minigames/kangaroo/kangaroo_actor.gd")
const Map = preload("res://scripts/minigames/kangaroo/maps/kangaroo_map.gd")
@export var map_scene: PackedScene
@export_range(1, 3) var team_size := 1
@export var physics_tick_rate := 100
@export var capture_mouse := true
@export var show_riders := true
@export_range(0.1, 2.0) var rider_exposure := 1.0
@export var spawn_marker: NodePath
@export var fall_height := -15.0
@export var initial_yaw := 0.0
@export var movement_settings: Resource
var first_person := false
@export var lock_first_person := false
var spawn_origin := Vector3(0, 0.02, 0)
var actors: Array[CharacterBody3D] = []
var player: CharacterBody3D
var camera: Camera3D
var first_person_view: Node3D
var yaw := 0.0
var pitch := -0.12
var previous_tick_rate := 60
var checkpoints: Dictionary = {}
var contacts: Array[Node3D] = []
@export_range(0,5) var countdown_seconds := 3
const Race = preload("res://scripts/minigames/kangaroo/outback_race.gd")
var race: Race
var boosts: Node3D
var race_hud: Control
var spider: Path3D

func _ready() -> void:
	previous_tick_rate = Engine.physics_ticks_per_second
	if movement_settings == null:
		movement_settings = preload("res://scripts/minigames/kangaroo/kangaroo_movement.gd").new()
	Engine.physics_ticks_per_second = physics_tick_rate
	if map_scene != null:
		var map := map_scene.instantiate() as Map
		assert(map != null, "Kangaroo maps must use kangaroo_map.gd")
		map.name = "Course"
		add_child(map)
		spawn_origin = to_local(map.spawn_position())
		initial_yaw = map.spawn_yaw()
		fall_height = to_local(map.to_global(Vector3(0, map.fall_height, 0))).y
		if map.has_node("Route/Finish") and map.has_node("InnerRoute"):
			race = Race.new(map,team_size*2)
			spider = map.get_node_or_null("RockSpider")
		if race and race.circuit:
			boosts = preload("res://scripts/minigames/kangaroo/coastal_boosts.gd").new()
			add_child(boosts)
			boosts.setup(map.get_node("Route"),movement_settings,race,int(get_meta("local_slot",0)))
		if spider:
			if has_meta("online"):
				spider.animal.hide()
			else:
				spider.roll()
		if race:
			race.recovery_changed.connect(func(actor: CharacterBody3D, origin: Vector3, heading: float):
				checkpoints[actor] = {"origin": origin, "yaw": heading})
	var marker := get_node_or_null(spawn_marker) as Node3D
	if marker != null:
		spawn_origin = marker.position if marker.get_parent() == self else to_local(marker.global_position)
	yaw = initial_yaw
	for team in 2:
		for index in team_size:
			var actor := Actor.new()
			actor.is_player = team * team_size + index == int(get_meta("local_slot", 0))
			actor.team_id = team
			if movement_settings != null:
				actor.settings = movement_settings
			add_child(actor)
			actor.position = participant_start(team * team_size + index)
			actor.view_yaw = yaw
			actor.boosts = boosts
			actor.race_slot = actors.size()
			actors.append(actor)
			actor.sync_mounted_contact()
			if not race:
				actor.landed.connect(_on_actor_landed.bind(actor))
			if race:
				var contact := preload("res://scripts/minigames/kangaroo/presentation/outback_contact.gd").new()
				add_child(contact)
				contact.wooden_course = race.circuit
				contact.bind(actor)
				contacts.append(contact)
			if actor.is_player:
				player = actor
			if show_riders:
				actor.visual = preload("res://scripts/minigames/kangaroo/presentation/kangaroo_visual.gd").new()
				actor.visual.appearance = preload("res://scripts/characters/character_catalog.gd").for_slot("kangaroo", team * team_size + index, "playable", team_size)
				actor.visual.body_exposure = rider_exposure
				actor.add_child(actor.visual)
	if lock_first_person:
		first_person = true
		pitch = -.29
		if is_instance_valid(player.visual):
			player.visual.hide()
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 73 if lock_first_person else 90
	camera.far = 1800
	add_child(camera)
	first_person_view = preload("res://scripts/minigames/kangaroo/presentation/kangaroo_first_person.gd").new()
	first_person_view.outback = lock_first_person
	camera.add_child(first_person_view)
	first_person_view.present(0, first_person, Vector3.ZERO)
	if race:
		race.restart(countdown_seconds)
		race.update(actors)
		if spider: spider.tick(0.,actors,camera,false)
		var layer := CanvasLayer.new()
		add_child(layer)
		race_hud = preload("res://scripts/minigames/kangaroo/presentation/outback_hud.gd").new()
		race_hud.race = race
		race_hud.slot = actors.find(player)
		layer.add_child(race_hud)
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	Engine.physics_ticks_per_second = previous_tick_rate
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if has_meta("online"):
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.002
		pitch = clampf(pitch - event.relative.y * 0.002, -1.2, 1.0)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if event.physical_keycode == KEY_R:
			reset()
		if event.physical_keycode == KEY_V and not lock_first_person:
			first_person = not first_person
			if is_instance_valid(player.visual):
				player.visual.visible = not first_person
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(_delta: float) -> void:
	if race:
		race.countdown = maxf(0,race.countdown-_delta)
		race.update(actors)
		if spider: spider.tick(_delta,actors,camera,race.countdown<=0.)
		if race.countdown > 0:
			for actor in actors:
				actor.move_input = Vector2.ZERO
				actor.jump_held = false
			return
	if capture_mouse and not has_meta("online"):
		var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		player.move_input = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))) if captured else Vector2.ZERO
		player.jump_held = captured and Input.is_physical_key_pressed(KEY_SPACE)
		player.view_yaw = yaw
	for actor in actors:
		if actor.position.y < fall_height:
			var index := actors.find(actor)
			if spider and actor.active:
				spider.patrol.fall(index,actor.global_position)
			var origin: Vector3 = to_global(participant_start(index))
			if checkpoints.has(actor):
				origin = checkpoints[actor].origin
				actor.view_yaw = checkpoints[actor].yaw
				if actor.is_player:
					yaw = actor.view_yaw
			actor.reset_at(origin)

func _on_actor_landed(actor: CharacterBody3D) -> void:
	for index in actor.get_slide_collision_count():
		var collision := actor.get_slide_collision(index)
		var surface := collision.get_collider() as Node3D
		if collision.get_normal().y > 0.7 and surface != null and surface.has_meta("checkpoint_origin"):
			checkpoints[actor] = {
				"origin": surface.to_global(surface.get_meta("checkpoint_origin")),
				"yaw": surface.get_meta("checkpoint_yaw")
			}

func _process(_delta: float) -> void:
	first_person_view.present(_delta, first_person, player.velocity)
	if race and race.countdown > 0:
		first_person_view.reticle.hide()
	var pivot := player.global_position + Vector3.UP * 1.65
	if first_person:
		camera.global_position = pivot + Vector3.UP*(.21 + first_person_view.bob*.75) if lock_first_person else pivot
		camera.rotation = Vector3(pitch, yaw, 0)
		camera.near = 0.05
		return
	var offset := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Vector3(0, 0.4, 4.5)
	var query := PhysicsRayQueryParameters3D.create(pivot, pivot + offset, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	camera.global_position = hit.position + hit.normal * 0.15 if not hit.is_empty() else pivot + offset
	camera.look_at(pivot)

func reset() -> void:
	if spider and not spider.replica:
		spider.roll()
	if race:
		race.restart(countdown_seconds)
	checkpoints.clear()
	yaw = initial_yaw
	pitch = -.29 if lock_first_person else -.12
	for i in actors.size():
		actors[i].reset_at(to_global(participant_start(i)))

func participant_start(index: int) -> Vector3:
	var member := index % team_size
	var lateral := 0.0
	if member > 0:
		lateral = -2.5 if member == 1 else 2.5
	return spawn_origin + Vector3(lateral, 0, (index / team_size) * 2.5)
