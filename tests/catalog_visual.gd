extends SceneTree
const Catalog = preload("res://scripts/characters/character_catalog.gd")
const Actor = preload("res://scripts/actor.gd")

func _initialize() -> void:
	call_deferred("run")

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://tests/catalog-" + label + ".png") == OK)

func run() -> void:
	root.size = Vector2i(1400, 800)
	var stage := Node3D.new()
	root.add_child(stage)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("#eee6d6")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 0.65
	stage.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35, -25, 0)
	stage.add_child(light)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0, 1.1, 9)
	camera.look_at(Vector3(0, 0.95, 0))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 7.5
	var actors := []
	var index := 0
	for id in ["indian_male", "indian_hero", "japanese_male", "japanese_female", "australian_surfer", "australian_outback", "japanese_center_part", "vietnamese_worker", "vietnamese_commuter"]:
		var actor := Actor.new()
		actor.appearance = Catalog.appearance(id)
		actor.set_physics_process(false)
		stage.add_child(actor)
		actor.set_physics_process(false)
		actor.position.x = (index - 4.0) * 0.8
		actor.face.automatic_blink = false
		actor.face.blink_timer.stop()
		actor.animator.advance(0)
		actor.animator.active = false
		actors.append(actor)
		index += 1
	await capture("front")
	for angle in [90, 180]:
		for actor in actors:
			actor.visual.rotation_degrees.y = angle
		await capture("view-%d" % angle)
	for actor in actors:
		actor.visual.rotation = Vector3.ZERO
	for expression in 8:
		for actor in actors:
			actor.face.set_expression(expression)
		await capture("expression-%d" % expression)
	# Rear/top close-up reproduces the reported Australian hair seam.
	for actor in actors:
		actor.hide()
	for i in [4, 5]:
		actors[i].show()
		actors[i].position.x = (i - 4.5) * 1.1
		actors[i].visual.rotation_degrees.y = 180
	camera.size = 2.7
	camera.position = Vector3(0, 2.5, 4)
	camera.look_at(Vector3(0, 1.15, 0))
	await capture("australian-rear-top")
	# Vietnamese wardrobe: both identities keep their facial resources when sharing clothes.
	for actor in actors:
		actor.hide()
	var vietnamese := []
	var roster: Array = Catalog.data().games.street_crossing.playable
	for slot in roster.size():
		var actor := Actor.new()
		actor.appearance = Catalog.appearance(roster[slot])
		stage.add_child(actor)
		actor.set_physics_process(false)
		actor.position = Vector3((slot % 5 - 2) * .95, 1.0 - (slot / 5) * 2.25, 0)
		actor.face.automatic_blink = false
		actor.face.blink_timer.stop()
		actor.animator.advance(0)
		actor.animator.active = false
		vietnamese.append(actor)
	camera.size = 4.6
	camera.position = Vector3(0, .65, 9)
	camera.look_at(Vector3(0, .65, 0))
	await capture("vietnamese-wardrobe-front")
	for angle in [90, 180]:
		for actor in vietnamese:
			actor.visual.rotation_degrees.y = angle
		await capture("vietnamese-wardrobe-%d" % angle)
	for actor in vietnamese:
		actor.hide()
	var british := []
	for id in ["british_arab_curly", "british_muslim_cap"]:
		var actor := Actor.new()
		actor.appearance = Catalog.appearance(id)
		stage.add_child(actor)
		actor.set_physics_process(false)
		actor.position.x = -.65 if british.is_empty() else .65
		actor.face.automatic_blink = false
		actor.face.blink_timer.stop()
		actor.animator.advance(0)
		actor.animator.active = false
		british.append(actor)
	camera.size = 2.5
	camera.position = Vector3(0, 1.0, 9)
	camera.look_at(Vector3(0, .9, 0))
	await capture("british-front")
	for angle in [90, 180]:
		for actor in british:
			actor.visual.rotation_degrees.y = angle
		await capture("british-view-%d" % angle)
	for actor in british:
		actor.visual.rotation = Vector3.ZERO
	for expression in 8:
		for actor in british:
			actor.face.set_expression(expression)
		await capture("british-expression-%d" % expression)
	print("TEST_RESULT: PASS")
	stage.queue_free()
	await process_frame
	quit()
