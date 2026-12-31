extends SceneTree
## Renders the picture of each instruction screen to assets/ui/briefings.
## Run with a window: godot --script tools/bake_briefings.gd [-- game numbers]
## The left half stays behind the panel, so the subject goes to the right.
const SIZE := Vector2i(1920, 1080)
const FOLDER := "res://assets/ui/briefings"
const SCENES = preload("res://scripts/multiplayer/network_match.gd").SCENES
var frame := SubViewport.new()
var eye: Camera3D

func _initialize() -> void:
	call_deferred("run")

func open(game: int, settings := {}) -> Node:
	var arena: Node = load(SCENES[game]).instantiate()
	for key in settings:
		arena.set(key, settings[key])
	frame.add_child(arena)
	eye = Camera3D.new()
	eye.far = 1800
	arena.add_child(eye)
	return arena

func hide_layers(node: Node) -> void:
	for child in node.get_children():
		if child is CanvasLayer:
			child.hide()
		hide_layers(child)

func save(game: int, arena: Node) -> void:
	hide_layers(arena)
	eye.make_current()
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := frame.get_texture().get_image()
	image.save_png("res://tests/briefing-%d.png" % game)
	image.convert(Image.FORMAT_RGB8)
	var picture := PortableCompressedTexture2D.new()
	picture.keep_compressed_buffer = true # Otherwise the saved file is empty.
	picture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY, false, 0.9)
	assert(ResourceSaver.save(picture, "%s/%d.res" % [FOLDER, game]) == OK)
	print("SHOT saved ", game)
	arena.queue_free()
	await process_frame
	await process_frame

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	frame.size = SIZE
	frame.own_world_3d = true
	frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	frame.msaa_3d = root.msaa_3d
	frame.screen_space_aa = root.screen_space_aa
	frame.positional_shadow_atlas_size = root.positional_shadow_atlas_size
	root.add_child(frame)
	var chosen := OS.get_cmdline_user_args()
	var painters := [subway, india, outback, circuit, street, knives]
	for game in painters.size():
		if chosen.is_empty() or str(game) in chosen:
			await painters[game].call(game)
	quit()

func subway(game: int) -> void:
	var arena := open(game, {"participant_count": 6})
	arena.set_physics_process(false)
	await create_timer(0.3).timeout
	arena.start_round()
	arena.advance(3.0)
	arena.passenger.phase = arena.Passenger.Phase.PHONE
	arena.player.request_capture(true, true)
	arena.player.tick(0.6, false, true)
	await create_timer(0.7).timeout
	eye.global_transform = arena.camera.global_transform
	eye.projection = arena.camera.projection
	eye.size = arena.camera.size * 0.82
	eye.h_offset = -eye.size * 0.42
	await save(game, arena)

func india(game: int) -> void:
	var arena := open(game, {"countdown_seconds": 0})
	await create_timer(0.4).timeout
	arena.set_physics_process(false)
	for actor in arena.actors:
		actor.set_physics_process(false)
		actor.hide()
	var thrower = arena.actors[0]
	var rival = arena.actors[1]
	var place := open_ground(arena)
	var ahead: Vector3 = place[1]
	thrower.global_position = place[0] - ahead * 1.2
	rival.global_position = place[0] + ahead * 1.2
	thrower.visual.rotation.y = atan2(ahead.x, ahead.z)
	rival.visual.rotation.y = atan2(-ahead.x, -ahead.z)
	thrower.show()
	rival.show()
	rival.play_clip("Dodge Left", 1.0, 0.0)
	thrower.play_clip("Overhand Throw", 1.0, 0.0)
	await create_timer(0.24).timeout
	thrower.animator.speed_scale = 0.0
	rival.animator.speed_scale = 0.0
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("754329")
	var shot := preload("res://scripts/projectile_visual.gd").create(paint)
	arena.add_child(shot)
	shot.global_position = place[0] + Vector3.UP * 1.65
	var middle: Vector3 = place[0] + Vector3.UP * 0.95
	eye.fov = 50
	eye.look_at_from_position(middle + ahead.cross(Vector3.UP) * 6.2 + Vector3.UP * 0.6, middle)
	eye.h_offset = -1.6
	eye.v_offset = -0.75
	await save(game, arena)

## Middle of a free stretch and its direction, with the longest view behind it.
func open_ground(arena: Node3D) -> Array:
	var space := arena.get_world_3d().direct_space_state
	var best := []
	var longest := -1.0
	for x in range(-14, 15):
		for z in range(-14, 15):
			var at := Vector3(x, 0, z)
			var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 2.5, at - Vector3.UP, 1))
			if floor_hit.is_empty() or absf(floor_hit.position.y) > 0.08:
				continue
			for ahead: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
				var across := ahead.cross(Vector3.UP)
				var clear := true
				for height in [0.3, 1.2]:
					var middle: Vector3 = at + Vector3.UP * height
					for goal in [ahead * 2.6, -ahead * 2.6, across * 6.5, across * 6.3 + ahead * 2.6, across * 6.3 - ahead * 2.6]:
						clear = clear and space.intersect_ray(PhysicsRayQueryParameters3D.create(middle, middle + goal, 1)).is_empty()
				if not clear:
					continue
				var from := at + Vector3.UP
				var behind := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - across * 40.0, 1))
				var view: float = 40.0 if behind.is_empty() else from.distance_to(behind.position)
				if view > longest:
					longest = view
					best = [at, ahead]
	assert(not best.is_empty(), "No free stretch for the picture")
	return best
func outback(game: int) -> void:
	await ride(game, 3)

func circuit(game: int) -> void:
	await ride(game, 6)

## Riders hopping over the first platforms, seen from the front.
func ride(game: int, first: int) -> void:
	var arena := open(game, {"capture_mouse": false, "countdown_seconds": 0, "team_size": 2})
	arena.set_process(false)
	arena.first_person_view.hide()
	arena.player.visual.show()
	await create_timer(0.4).timeout
	arena.set_physics_process(false)
	var route: Array = arena.get_node("Course/Route").get_children()
	var riders := [arena.actors[0], arena.actors[1], arena.actors[2]]
	for i in riders.size():
		var from: Vector3 = route[first + i].global_position
		var to: Vector3 = route[first + i + 1].global_position
		riders[i].view_yaw = atan2(from.x - to.x, from.z - to.z)
		riders[i].reset_at(from + Vector3.UP * 0.1)
	arena.actors[3].hide()
	await create_timer(0.5).timeout
	for rider in riders:
		rider.jump_held = true
		rider.move_input = Vector2(0, 1)
	await create_timer(0.3).timeout
	for rider in riders:
		rider.set_physics_process(false)
	var lead = riders[1]
	var ahead: Vector3 = Basis(Vector3.UP, lead.view_yaw) * Vector3.FORWARD
	var side := ahead.cross(Vector3.UP)
	var focus: Vector3 = lead.global_position + Vector3.UP * 0.9
	eye.fov = 55
	eye.look_at_from_position(focus + ahead * 3.6 + side * 2.8 + Vector3.UP * 0.8, focus)
	eye.h_offset = -1.35
	await save(game, arena)

func street(game: int) -> void:
	var arena := open(game, {"team_size": 3, "free_for_all": true})
	arena.start()
	await create_timer(1.2).timeout
	for bot in arena.bots:
		bot.enabled = false
	var spots := [Vector3(1.5, 0.02, 7.2), Vector3(-0.6, 0.02, 5.2), Vector3(3.4, 0.02, 8.6)]
	for i in spots.size():
		arena.actors[i].position = spots[i]
		arena.traffic.sync_actor(arena.actors[i])
		arena.actors[i].move_input = Vector2(0, 1)
	arena.player.wants_sprint = true
	await create_timer(0.25).timeout
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	eye.global_transform = arena.camera.global_transform
	eye.projection = arena.camera.projection
	eye.size = arena.camera.size * 0.62
	eye.h_offset = -eye.size * 0.42
	await save(game, arena)

func knives(game: int) -> void:
	var arena := open(game)
	arena.set_process_unhandled_input(false)
	arena.play()
	await create_timer(0.5).timeout
	arena.set_physics_process(false)
	arena.set_process(false)
	var a = arena.actors[1]
	var b = arena.actors[2]
	var ahead: Vector3 = -a.global_basis.z
	b.global_position = a.global_position + ahead * 1.75
	b.rotation.y = a.rotation.y + PI
	a.request_cut(true)
	for step in 14:
		a.advance(1.0 / 60.0, Vector2.ZERO, true)
	var middle: Vector3 = a.global_position + ahead * 0.9 + Vector3.UP * 0.95
	eye.fov = 50
	eye.look_at_from_position(middle + ahead.cross(Vector3.UP) * 3.7 + Vector3.UP * 0.35, middle)
	eye.h_offset = -1.35
	await create_timer(0.2).timeout
	await save(game, arena)
