extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("f0ebe1")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.62
	root.world_3d.environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38,-35,0)
	root.add_child(light)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.set_orthogonal(4.35,0.01,60)
	camera.position = Vector3(0,2,20)
	var models := []
	for id in ["surfer15.tscn","base15.scn","explorer15.tscn"]:
		var model = load("res://assets/characters/"+id).instantiate()
		model.position.x = (models.size()-1)*2.54
		models.append(model)
		root.add_child(model)
		model.get_node("AnimationPlayer").active = false
		var sk: Skeleton3D = model.get_node("Scene/Root/Skeleton3D")
		var body: MeshInstance3D = sk.get_node("Body")
		if id=="base15.scn":
			var clay := StandardMaterial3D.new()
			clay.albedo_color = Color("a5b8c1")
			body.material_override = clay
		else:
			model.set_expression(0)
			model.blink.stop()
		for j in body.skin.get_bind_count():
			sk.set_bone_global_pose(j,body.skin.get_bind_pose(j).affine_inverse())
	for view in ["front","side"]:
		for model in models:
			model.rotation.y = 0.0 if view=="front" else -PI/2
		await process_frame
		await RenderingServer.frame_post_draw
		var path: String = "res://tests/base15-"+view+".png"
		assert(root.get_texture().get_image().save_png(path)==OK)
	print("TEST_RESULT: PASS")
	quit()
