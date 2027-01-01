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
var hud: CanvasLayer
const Championship = preload("res://scripts/multiplayer/championship.gd")
const Settings = preload("res://scripts/settings.gd")
## The race goes on until everyone crosses or the time runs out.
@export_range(10.0, 600.0, 1.0) var race_duration := 180.0
var finished := false
## Once the local rider crosses, the camera shows this rider from behind.
var watched: CharacterBody3D
var watch_yaw := 0.0
var watch_delay := 0.0
## A rider picked with a click stays in view until the finish, whoever leads.
var chosen := false
## Online names by slot, shown while watching.
var names := {}
var rest_yaws := {}
const WATCH_AFTER := 1.6
## Shortest time on one rider, so that a close fight does not keep cutting.
const WATCH_HOLD := 3.0
const WATCH_PITCH := -0.2
const LANE_WIDTH := 1.8
## Riders from the left lane to the right one.
var grid: Array = []
## From the starting line to the first landing. Every lane is equally far from it.
const FIRST_LANDING := 11.0
## Back of the finish deck, clear of the landing area.
const REST_DEPTH := 4.4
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
			race.arrived.connect(present_arrival)
	var marker := get_node_or_null(spawn_marker) as Node3D
	if marker != null:
		spawn_origin = marker.position if marker.get_parent() == self else to_local(marker.global_position)
	yaw = initial_yaw
	grid = range(team_size * 2)
	for index in team_size * 2:
		var actor := Actor.new()
		actor.is_player = index == int(get_meta("local_slot", 0))
		actor.team_id = index
		if movement_settings != null:
			actor.settings = movement_settings
		add_child(actor)
		actor.position = participant_start(index)
		actor.view_yaw = yaw
		actor.boosts = boosts
		actor.race_slot = index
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
			actor.visual.appearance = preload("res://scripts/characters/character_catalog.gd").for_slot("kangaroo", index, "playable", team_size)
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
		hud = preload("res://scripts/minigames/kangaroo/presentation/kangaroo_hud.gd").new()
		race_hud = hud.race_hud
		race_hud.race = race
		race_hud.slot = actors.find(player)
		add_child(hud)
		hud.restart_requested.connect(reset)
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if race:
		preload("res://scripts/ui/match_briefing.gd").offer(self, 3 if race.circuit else 2)
		if not has_meta("online"):
			preload("res://scripts/ui/practice_pause.gd").attach(self, reset, func(): return not finished, tr("WASD: move · Mouse: steer\nHold Space: keep hopping\nR: restart · Esc: pause"))

func _exit_tree() -> void:
	Engine.physics_ticks_per_second = previous_tick_rate
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if watched and event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_LEFT:
			switch_watch(1)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			switch_watch(-1)
	if has_meta("online"):
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var turn: Vector2 = event.relative * 0.002 * Settings.mouse_speed
		yaw -= turn.x
		pitch = clampf(pitch - turn.y, -1.2, 1.0)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE and not race:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if event.physical_keycode == KEY_R:
			reset()
		if event.physical_keycode == KEY_V and not lock_first_person:
			first_person = not first_person
			if is_instance_valid(player.visual):
				player.visual.visible = not first_person
	if event is InputEventMouseButton and event.pressed and not finished:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(_delta: float) -> void:
	if race:
		if not finished:
			race.elapsed = minf(race_duration,race.elapsed+maxf(0.,_delta-race.countdown))
			race.countdown = maxf(0,race.countdown-_delta)
			race.update(actors)
			check_finish()
		if spider: spider.tick(_delta,actors,camera,race.countdown<=0.)
		if race.countdown > 0:
			for actor in actors:
				actor.move_input = Vector2.ZERO
				actor.jump_held = false
			return
	if capture_mouse and not has_meta("online") and not finished and not has_arrived(player):
		var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		player.move_input = Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))) if captured else Vector2.ZERO
		player.jump_held = captured and Input.is_physical_key_pressed(KEY_SPACE)
		player.view_yaw = yaw
	if race:
		for order in race.arrivals.size():
			rest_at_finish(order,_delta)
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
			if has_arrived(actor):
				origin = rest_spot(race.arrivals.find(index))
			actor.reset_at(origin)

func has_arrived(actor: CharacterBody3D) -> bool:
	return race != null and actors.find(actor) in race.arrivals

## Riders the race waits for. Nobody rides the other mounts in practice.
func competes(actor: CharacterBody3D) -> bool:
	return not actor.has_meta("vacant") and (has_meta("online") or actor == player)

func time_left() -> float:
	return race_duration-race.elapsed

func everyone_crossed() -> bool:
	return actors.all(func(actor: CharacterBody3D): return has_arrived(actor) or not competes(actor))

func check_finish() -> void:
	if time_left() <= 0. or everyone_crossed():
		end_race()

## Also runs on online replicas, so it only presents the arrival.
func present_arrival(index: int) -> void:
	var actor := actors[index]
	actor.mounted_contact.collision_layer = 0
	actor.mounted_contact.collision_mask = 0
	if actor == watched:
		watch_delay = WATCH_AFTER
	if actor != player:
		return
	watch(player)
	watch_yaw = yaw
	watch_delay = WATCH_AFTER
	if is_instance_valid(player.visual):
		player.visual.show()
	hud.announce_place(Championship.place_of(match_report(),index))

func rest_spot(order: int) -> Vector3:
	var lane := (floori(order*.5)+.5)*LANE_WIDTH*(1 if order%2 else -1)
	return race.home.to_global(Vector3(lane,.52,REST_DEPTH))

## Ride to a free place at the back of the deck, then face the course.
func rest_at_finish(order: int, delta: float) -> void:
	var actor := actors[race.arrivals[order]]
	var offset := (rest_spot(order)-actor.global_position)*Vector3(1,0,1)
	var heading := initial_yaw
	var riding := offset.length() > .15
	if riding:
		heading = atan2(-offset.x,-offset.z)
	# Online, the view of the player keeps changing the actor. The heading here does not depend on it.
	rest_yaws[actor] = lerp_angle(rest_yaws.get(actor,actor.view_yaw),heading,1.-exp(-7.*delta))
	actor.view_yaw = rest_yaws[actor]
	actor.jump_held = false
	actor.move_input = Vector2.ZERO
	if riding:
		var step := Basis(Vector3.UP,-actor.view_yaw)*offset.limit_length(.6)
		actor.move_input = Vector2(step.x,-step.z)

func end_race() -> void:
	for actor in actors:
		if not has_arrived(actor):
			actor.active = false
			actor.velocity = Vector3.ZERO
	finish_replica()

func match_report() -> Array:
	var report := []
	for i in actors.size():
		if not competes(actors[i]):
			continue
		var order := race.arrivals.find(i)
		if order >= 0:
			report.append({"slot": i, "order": [1,-race.finish_times[order]], "value": race.finish_times[order], "share": 1.0})
		else:
			report.append({"slot": i, "order": [0,race.progress[i]], "value": -1, "share": 0.5})
	return report

func match_state() -> Dictionary:
	return {"elapsed": race.elapsed, "arrivals": race.arrivals, "times": race.finish_times}

func apply_match_state(state: Dictionary) -> void:
	race.elapsed = state.elapsed
	for order in range(race.arrivals.size(),state.arrivals.size()):
		race.arrive(state.arrivals[order],state.times[order])

func finish_replica() -> void:
	finished = true
	hud.show_result(Championship.place_of(match_report(),actors.find(player)),has_arrived(player),everyone_crossed())
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func watch(actor: CharacterBody3D) -> void:
	watched = actor
	watch_yaw = actor.view_yaw
	if boosts:
		boosts.slot = actors.find(actor)
	hud.caption.present(names.get(actor.team_id,"") if actor != player else "",actor.team_id)

## The next or the previous rider still racing, once the local player has crossed.
func switch_watch(step: int) -> void:
	# The first moment stays on the arrival, so a late click does not skip it.
	if finished or watched == null or watched == player:
		return
	var racing := actors.filter(func(actor: CharacterBody3D): return competes(actor) and not has_arrived(actor))
	if racing.is_empty():
		return
	var at := racing.find(watched)
	if at < 0 and step < 0:
		at = 0
	chosen = true
	var next: CharacterBody3D = racing[posmod(at+step,racing.size())]
	if next != watched:
		watch(next)
		watch_delay = 0.0

## After crossing, watch the leader among those still racing.
func update_watched(delta: float) -> void:
	watch_delay -= delta
	if not has_arrived(watched):
		watch_yaw = lerp_angle(watch_yaw,watched.view_yaw,1.-exp(-5.*delta))
	if watch_delay > 0 or finished:
		return
	var racing := competes(watched) and not has_arrived(watched)
	if not racing:
		chosen = false
	if chosen:
		return
	var next := watched if racing else null
	for i in actors.size():
		if competes(actors[i]) and not has_arrived(actors[i]) and (next == null or race.progress[i] > race.progress[actors.find(next)]):
			next = actors[i]
	if next != null and next != watched:
		watch(next)
		watch_delay = WATCH_HOLD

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
	if race:
		hud.clock.refresh(0.,time_left(),int(race_duration))
	if watched:
		update_watched(_delta)
	first_person_view.present(_delta, first_person and not watched, player.velocity)
	if race and race.countdown > 0:
		first_person_view.reticle.hide()
	var pivot := (watched if watched else player).global_position + Vector3.UP * 1.65
	if first_person and not watched:
		camera.global_position = pivot + Vector3.UP*(.21 + first_person_view.bob*.75) if lock_first_person else pivot
		camera.rotation = Vector3(pitch, yaw, 0)
		camera.near = 0.05
		return
	var offset := Basis(Vector3.UP, watch_yaw if watched else yaw) * Basis(Vector3.RIGHT, WATCH_PITCH if watched else pitch) * Vector3(0, 0.4, 4.5)
	var query := PhysicsRayQueryParameters3D.create(pivot, pivot + offset, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	camera.global_position = hit.position + hit.normal * 0.15 if not hit.is_empty() else pivot + offset
	camera.look_at(pivot)

func reset() -> void:
	if spider and not spider.replica:
		spider.roll()
	if race:
		race.restart(countdown_seconds)
		hud.start()
		if finished and capture_mouse:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	finished = false
	watched = null
	chosen = false
	rest_yaws.clear()
	if boosts:
		boosts.slot = actors.find(player)
	if is_instance_valid(player.visual):
		player.visual.visible = not first_person
	checkpoints.clear()
	yaw = initial_yaw
	pitch = -.29 if lock_first_person else -.12
	for i in actors.size():
		if not actors[i].has_meta("vacant"):
			actors[i].active = true
			actors[i].mounted_contact.collision_layer = 2
			actors[i].mounted_contact.collision_mask = 2
			actors[i].view_yaw = initial_yaw
		actors[i].reset_at(to_global(participant_start(i)))

## Online, once the empty seats are known. The same seed gives everyone the same lanes.
func draw_grid(draw_seed: int) -> void:
	grid = range(actors.size()).filter(func(i: int): return competes(actors[i]))
	var rng := RandomNumberGenerator.new()
	rng.seed = draw_seed
	for i in range(grid.size()-1,0,-1):
		var other := rng.randi_range(0,i)
		var rider: int = grid[i]
		grid[i] = grid[other]
		grid[other] = rider
	for i in grid:
		actors[i].position = participant_start(i)
		actors[i].sync_mounted_contact()

## One row, slightly curved so that the outer lanes are not longer.
func participant_start(index: int) -> Vector3:
	var lateral := (grid.find(index)-(grid.size()-1)*.5)*LANE_WIDTH
	var advance := FIRST_LANDING-sqrt(FIRST_LANDING*FIRST_LANDING-lateral*lateral)
	return spawn_origin + Basis(Vector3.UP,initial_yaw)*Vector3(lateral,0,-advance)
