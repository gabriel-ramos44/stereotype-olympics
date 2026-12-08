extends Node3D

const Actor = preload("res://scripts/actor.gd")
const Projectile = preload("res://scripts/projectile.gd")
var player: CharacterBody3D
var opponent: CharacterBody3D
var camera: Camera3D
@export_range(0.0, 1.0) var hit_shake_strength := 0.65
var shake_remaining := 0.0
var camera_height := 1.65
var yaw := 0.0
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
	build_arena()
	player = Actor.new()
	player.name = "Player"
	player.is_player = true
	player.arena = self
	player.position = Vector3(0, 0.05, 10)
	add_child(player)
	opponent = Actor.new()
	opponent.name = "Opponent"
	opponent.arena = self
	opponent.position = Vector3(0, 0.05, -8)
	add_child(opponent)
	camera = Camera3D.new()
	camera.current = true
	camera.fov = 72
	add_child(camera)
	for at in [Vector3(-7, 0, -5), Vector3(7, 0, 5), Vector3(0, 0, 0)]:
		var pickup := preload("res://scripts/ammo_pickup.gd").new()
		pickup.arena = self
		pickup.position = at
		add_child(pickup)
		pickups.append(pickup)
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
			launch(throw_origin(), throw_velocity(), player)
			charging = false
			cooldown = 0.95

func throw_origin() -> Vector3:
	return player.get_throw_origin()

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

func launch(origin: Vector3, initial: Vector3, owner_actor: Node3D) -> void:
	if finished:
		return
	owner_actor.begin_throw(origin, initial)

func spawn_projectile(origin: Vector3, initial: Vector3, owner_actor: Node3D) -> void:
	if finished:
		return
	var projectile := Projectile.new()
	projectile.position = origin
	projectile.flight_velocity = initial
	projectile.thrower = owner_actor
	add_child(projectile)

func impact(point: Vector3, normal := Vector3.UP) -> void:
	var splash := Node3D.new()
	add_child(splash)
	splash.position = point + normal * 0.015
	var stain := MeshInstance3D.new()
	var blob := SphereMesh.new()
	blob.radius = 0.24
	blob.height = 0.48
	stain.mesh = blob
	stain.scale = Vector3(1, 0.06, 1)
	stain.quaternion = Quaternion(Vector3.UP, normal.normalized())
	stain.material_override = material(Color("754329"))
	splash.add_child(stain)
	var brown := material(Color("754329"))
	for i in range(9):
		var drop := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = randf_range(0.035, 0.085)
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 8
		sphere.rings = 4
		drop.mesh = sphere
		drop.material_override = brown
		splash.add_child(drop)
		var direction := Vector3(randf_range(-1, 1), randf_range(0.2, 1), randf_range(-1, 1)).normalized()
		var tween := create_tween().set_parallel(true)
		tween.tween_property(drop, "position", direction * randf_range(0.3, 0.8), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(drop, "scale", Vector3.ZERO, 0.45)
	var cleanup := create_tween()
	cleanup.tween_interval(0.5)
	cleanup.tween_callback(splash.queue_free)

func end_round(won: bool) -> void:
	finished = true
	charging = false
	player.finish_round(won)
	opponent.finish_round(not won)
	message = tr("VICTORY!  •  R to play again") if won else tr("ROUND OVER  •  R to try again")
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	return mat

func block(at: Vector3, size: Vector3, color: Color, solid := true) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material(color)
	mesh.position = at
	add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.position = at
		body.add_child(collision)
		add_child(body)

func build_arena() -> void:
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("c5d9df")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("e4edf5")
	settings.ambient_light_energy = 0.4
	settings.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.environment = settings
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -30, 0)
	sun.light_color = Color("fff4e6")
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	add_child(sun)
	block(Vector3(0, -0.25, 0), Vector3(34, 0.5, 44), Color("cfac80"))
	block(Vector3(0, 0.015, 0), Vector3(13, 0.03, 33), Color("b5a28b"), false)
	for x in [-12.8, 12.8]:
		block(Vector3(x, 0.6, 0), Vector3(0.4, 1.2, 35), Color("bc7958"))
	for z in [-17.8, 17.8]:
		block(Vector3(0, 0.6, z), Vector3(26, 1.2, 0.4), Color("bc7958"))
	for side in [-1, 1]:
		for i in range(5):
			var model: Node3D = load("res://assets/kenney_modular-buildings/Models/GLB format/building-sample-house-%s.glb" % ["a", "b", "c"][i % 3]).instantiate()
			model.position = Vector3(side * 15, 0, -14 + i * 7)
			model.rotation.y = -side * PI / 2
			model.scale = Vector3.ONE * 2.6
			add_child(model)
			for mesh in model.find_children("*", "MeshInstance3D", true, false):
				mesh.create_trimesh_collision()
			# Saffron and teal market awnings along the courtyard.
			block(Vector3(side * 10.3, 2.6, -13 + i * 7), Vector3(3, 0.12, 2.4), Color("cd7547") if i % 2 == 0 else Color("438d86"), false)
			for dz in [-1.05, 1.05]:
				block(Vector3(side * 9.0, 1.25, -13 + i * 7 + dz), Vector3(0.09, 2.5, 0.09), Color("795642"))
	# Tricolor pennants, a light visual cue while mechanics remain the focus.
	for z in [-5, 6]:
		for i in range(19):
			var x := -11.0 + i * 1.2
			block(Vector3(x, 4.6 - 0.7 * sin(float(i) / 18 * PI), z), Vector3(0.65, 0.4, 0.035), [Color("ec8d3c"), Color("fff3dd"), Color("4c936d")][i % 3], false)
	for at in [Vector3(-5, 0.55, 0), Vector3(5, 0.55, -3)]:
		block(at, Vector3(1.5, 1.1, 1.5), Color("a87851"))

func build_hud() -> void:
	hud = preload("res://scripts/ui/match_hud.gd").new()
	hud.arena = self
	add_child(hud)

func refresh_hud() -> void:
	hud.refresh_health()






func nearest_ammo(origin: Vector3) -> Node3D:
	var best: Node3D
	var distance := INF
	for pickup in pickups:
		var candidate := origin.distance_squared_to(pickup.position)
		if pickup.cooldown <= 0 and candidate < distance:
			best = pickup
			distance = candidate
	return best
