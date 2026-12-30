extends SceneTree
## Run with Godot --resolution 384x384 --script tools/bake_base15_icons.gd -- japanese_suit
const Catalog = preload("res://scripts/characters/character_catalog.gd")
const Face = preload("res://scripts/characters/character_appearance.gd").FaceExpression
const SIZE := 96

func _initialize() -> void:
	call_deferred("bake")

func bake() -> void:
	var id := OS.get_cmdline_user_args()[0]
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(384,384)
	root.msaa_3d = Viewport.MSAA_4X
	root.transparent_bg = true
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.65
	root.world_3d.environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38,-35,0)
	root.add_child(light)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.set_orthogonal(1.50,0.01,60)
	camera.position = Vector3(0,3.05,20)
	var group: Dictionary = Catalog.data().variant_sets[id]
	for palette in group.palettes:
		for hairstyle in group.hairstyles:
			await bake_icon(id,palette.id,hairstyle)
	quit()

func bake_icon(id: String, palette: String, hairstyle: String) -> void:
	var model = preload("res://assets/characters/base15.scn").instantiate()
	model.appearance = Catalog.styled(id,palette,hairstyle,false)
	model.external_animation = true
	root.add_child(model)
	var rig: Skeleton3D = model.get_node("Scene/Root/Skeleton3D")
	var skin: Skin = rig.get_node("Body").skin
	for j in skin.get_bind_count():
		rig.set_bone_global_pose(j,skin.get_bind_pose(j).affine_inverse())
	var sheet := Image.create(SIZE,SIZE*2,false,Image.FORMAT_RGBA8)
	for row in 2:
		model.set_expression(Face.NEUTRAL if row==0 else Face.IMPACT,true)
		model.blink.stop()
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGBA8)
		for y in frame.get_height():
			for x in frame.get_width():
				if (Vector2(x,y)+Vector2.ONE*0.5).distance_to(Vector2(frame.get_size())*0.5)>frame.get_width()*0.5:
					frame.set_pixel(x,y,Color.TRANSPARENT)
		frame.resize(SIZE,SIZE,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(frame,Rect2i(0,0,SIZE,SIZE),Vector2i(0,row*SIZE))
	sheet.fix_alpha_edges()
	sheet.save_png("res://tests/icon-"+id+"-"+palette+"-"+hairstyle+".png")
	sheet.generate_mipmaps()
	var path := Catalog.icon_path(id,palette,hairstyle)
	var error := ResourceSaver.save(ImageTexture.create_from_image(sheet),path,ResourceSaver.FLAG_COMPRESS)
	assert(error == OK)
	model.free()
