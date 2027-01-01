extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# The four models side by side need a wide frame.
	root.size = Vector2i(1800,320)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("19b6d2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.62
	root.world_3d.environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38,-35,0)
	root.add_child(light)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0,2.395,20)
	camera.set_orthogonal(0.59,0.01,60)
	var args := OS.get_cmdline_user_args()
	var id := "explorer15" if args.is_empty() else args[0]
	assert(id.is_valid_identifier())
	var subject := load("res://assets/characters/"+id+".tscn") as PackedScene
	var models := []
	for i in 4:
		var model := subject.instantiate()
		root.add_child(model)
		model.position.x = (i-1.5)*0.88
		models.append(model)
		model.get_node("AnimationPlayer").active = false
		var sk: Skeleton3D = model.get_node("Scene/Root/Skeleton3D")
		var skin: Skin = sk.get_node("Body").skin
		for j in skin.get_bind_count():
			sk.set_bone_global_pose(j,skin.get_bind_pose(j).affine_inverse())
	for view in 2:
		for i in 4:
			models[i].rotation_degrees.y = [[0,-90,90,180],[-45,45,-135,135]][view][i]
		await process_frame
		await RenderingServer.frame_post_draw
		var path := "res://tests/"+id+"-neck%s.png" % ("" if view==0 else "-angles")
		var frame := root.get_texture().get_image()
		# The central neck and shoulder junction must occlude the backdrop.
		for i in 4:
			var center := frame.get_width()*0.5+(i-1.5)*0.88*frame.get_height()/camera.size
			for y in range(int(frame.get_height()*0.24),int(frame.get_height()*0.55)):
				var width := 0.37 if y>=frame.get_height()*0.30 else 0.30
				for dx in range(-int(frame.get_height()*width),int(frame.get_height()*width)):
					assert(not is_backdrop(frame.get_pixel(int(center)+dx,y),env.background_color),"Open neckline at view %d, model %d" % [view,i])
		assert(frame.save_png(path)==OK)
	print("PASS: neckline coverage at 8 angles")
	print("TEST_RESULT: PASS")
	quit()

# A wide beard or turban can cover every corner of the frame.
static func is_backdrop(pixel: Color, backdrop: Color) -> bool:
	return maxf(absf(pixel.r-backdrop.r),maxf(absf(pixel.g-backdrop.g),absf(pixel.b-backdrop.b)))<0.012

