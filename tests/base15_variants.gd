extends SceneTree
const Catalog = preload("res://scripts/characters/character_catalog.gd")
const Base = preload("res://assets/characters/base15.scn")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seen := []
	for size in [1,2,3]:
		var looks := []
		for slot in size*2:
			var selected := Catalog.for_slot("kangaroo",slot,"playable",size)
			assert(selected not in looks)
			looks.append(selected)
		assert(looks[0].variant_id == "original")
		if size == 1:
			assert(looks[1].variant_id == "original")
	var expected := ["original","forest","tropical","original","coral","desert"]
	for slot in 6:
		var rider := Catalog.for_slot("kangaroo",slot,"playable",3)
		assert(rider is Catalog.Base15 and rider.variant_id == expected[slot])
		assert(rider not in seen and rider == Catalog.for_slot("kangaroo",slot,"playable",3))
		assert(rider.expression_atlas == Catalog.for_slot("kangaroo",slot%2).expression_atlas)
		seen.append(rider)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("f4ebd7")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.62
	root.world_3d.environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38,-35,0)
	root.add_child(light)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.set_orthogonal(4.6,0.01,60)
	camera.position = Vector3(0,2,20)
	var explorer := "explorer15" in OS.get_cmdline_user_args()
	var character := "australian_outback" if explorer else "australian_surfer"
	var source := Catalog.variant(character,"original",true) as Catalog.Base15
	var models := []
	for i in 3:
		var id: String = Catalog.data().variant_sets[character].palettes[i].id
		var look := Catalog.variant(character,id,true) as Catalog.Base15
		assert(look == Catalog.variant(character,id,true))
		assert(look.hair == source.hair and look.shirt == source.shirt and look.shorts == source.shorts)
		assert(look.skin_texture == source.skin_texture and look.expression_atlas == source.expression_atlas)
		var actor = Base.instantiate()
		if not explorer and id == "tropical":
			assert(look.skin_gain == source.skin_gain)
		actor.appearance = look
		root.add_child(actor)
		actor.position.x = (i-1)*2.45
		actor.rotation_degrees.y = -14
		actor.get_node("AnimationPlayer").advance(0.12)
		actor.get_node("AnimationPlayer").pause()
		actor.blink.stop()
		models.append(actor)
		var shirt = actor.get_node("Scene/Root/Skeleton3D/Shirt")
		assert((shirt.material_override != null) == (i!=0))
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://tests/explorer15-variants.png" if explorer else "res://tests/surfer15-variants.png")==OK)
	models[1].set_expression(4)
	assert(models[0].pose.frame == 0 and models[2].pose.frame == 0)
	for actor in models:
		actor.hide()
	var race = preload("res://tests/fixtures/kangaroo_fixture.gd").create()
	race.team_size = 3
	race.capture_mouse = false
	race.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(race)
	camera.make_current()
	camera.size = 3.15
	camera.position.y = 1.26
	assert(race.actors.size() == 6)
	for slot in 6:
		var actor = race.actors[slot]
		assert(actor.visual.appearance == seen[slot] and actor.visual.motion != null)
		actor.position = Vector3((slot-2.5)*0.88,0,0)
		actor.rotation_degrees.y = 164
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://tests/kangaroo-variants.png")==OK)
	print("PASS: stable 2x3 slots, shared parts and independent faces")
	print("TEST_RESULT: PASS")
	quit()

