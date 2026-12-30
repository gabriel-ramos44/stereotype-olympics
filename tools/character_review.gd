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
	var args := OS.get_cmdline_user_args()
	assert(args.size()==1 and args[0].is_valid_identifier())
	var id := args[0]
	var size := root.size
	var sheet := Image.create(size.x,size.y*3,false,Image.FORMAT_RGB8)
	var base := preload("res://assets/characters/base15.scn")
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color("a5b8c1")
	var models := Node3D.new()
	root.add_child(models)
	var step := camera.size*size.x/size.y/4.0
	var cfg := {}
	if id!="base15":
		cfg = JSON.parse_string(FileAccess.get_file_as_string("res://tools/characters/"+id+".json"))
	var source := load("res://assets/characters/"+id+".tscn") as PackedScene if id!="base15" else base
	var catalog := str(cfg.get("catalog",""))
	var palettes := []
	if catalog!="":
		palettes = Catalog.data().variant_sets[catalog].palettes
	for row in 3:
		for col in 4:
			var neutral := id=="base15" or (row==0 and col==0)
			var actor = (base if neutral else source).instantiate()
			if row==2 and col<palettes.size():
				actor.appearance = Catalog.variant(catalog,palettes[col].id,true)
			models.add_child(actor)
			actor.position.x = (col-1.5)*step
			var player: AnimationPlayer = actor.get_node("AnimationPlayer")
			var sk: Skeleton3D = actor.get_node("Scene/Root/Skeleton3D")
			var body: MeshInstance3D = sk.get_node("Body")
			if neutral:
				body.material_override = clay
			else:
				actor.blink.stop()
			if row==1:
				actor.position.x += [-0.1,-0.55,0.34,0.04][col]
				actor.position.y += 0.09
			if row==0:
				player.active = false
				for j in body.skin.get_bind_count():
					sk.set_bone_global_pose(j,body.skin.get_bind_pose(j).affine_inverse())
				actor.rotation_degrees.y = [0,0,-90,180][col]
			else:
				var clip: String = ["Idle","Overhand Throw","Sprint","Crouch Idle"][col] if row==1 else "Idle"
				actor.rotation_degrees.y = [-15,25,-45,150][col] if row==1 else -14
				player.play(clip)
				player.seek(player.current_animation_length*0.28,true)
				player.pause()
				if row==2 and col==3:
					actor.scale *= 2.05
					actor.position.y = -4.46
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		if id=="base15":
			assert(frame.get_region(Rect2i(size.x/4,0,size.x/4,size.y)).save_png("res://tests/base15-reference.png")==OK)
			print("REVIEW base15")
			quit()
			return
		sheet.blit_rect(frame,Rect2i(Vector2i.ZERO,size),Vector2i(0,row*size.y))
		for actor in models.get_children():
			actor.free()
	if cfg.has("concept"):
		var ref := Image.load_from_file(ProjectSettings.globalize_path("res://"+str(cfg.concept)))
		if ref and not ref.is_empty():
			ref.convert(Image.FORMAT_RGB8)
			var factor := minf(size.x/4.0/ref.get_width(),float(size.y)/ref.get_height())
			ref.resize(roundi(ref.get_width()*factor),roundi(ref.get_height()*factor),Image.INTERPOLATE_LANCZOS)
			# Reuse the idle cell when a concept is available.
			sheet.fill_rect(Rect2i(0,size.y,size.x/4,size.y),env.background_color)
			var corner := Vector2i((size.x/4-ref.get_width())/2,size.y+(size.y-ref.get_height())/2)
			sheet.blit_rect(ref,Rect2i(Vector2i.ZERO,ref.get_size()),corner)
	assert(sheet.save_png("res://tests/"+id+"-review.png")==OK)
	print("REVIEW ",id)
	quit()

const Catalog = preload("res://scripts/characters/character_catalog.gd")

