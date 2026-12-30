extends SceneTree
## Run with --resolution 512x512 --script tools/bake_stadium_plants.gd
## Bake the local Stylized Nature MegaKit models for the fixed title camera.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.transparent_bg = true
	root.msaa_3d = Viewport.MSAA_4X
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position.z = 30
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("c6e9ff")
	camera.environment.ambient_light_energy = 0.43
	root.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-72,0)
	sun.light_color = Color("ffdb98")
	sun.light_energy = 1.32
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70
	root.add_child(sun)
	const TREE = preload("res://assets/Stylized Nature MegaKit[Standard]/OBJ/CommonTree_5.obj")
	const BUSH = preload("res://assets/Stylized Nature MegaKit[Standard]/OBJ/Bush_Common_Flowers.obj")
	const LEAVES = preload("res://assets/Stylized Nature MegaKit[Standard]/textures/Leaves_NormalTree_C.png")
	await bake(camera,TREE,[preload("res://assets/Stylized Nature MegaKit[Standard]/textures/Bark_NormalTree.png"),LEAVES],"tree",384)
	await bake(camera,BUSH,[LEAVES,preload("res://assets/Stylized Nature MegaKit[Standard]/textures/Flowers.png")],"bush",192)
	quit()

func bake(camera: Camera3D, mesh: Mesh, textures: Array, id: String, size: int) -> void:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	var bounds := mesh.get_aabb()
	camera.size = maxf(bounds.size.x,bounds.size.y)*1.02
	model.position = -bounds.get_center()
	for i in textures.size():
		var material := StandardMaterial3D.new()
		material.albedo_texture = textures[i]
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = 1
		material.backlight_enabled = true
		material.backlight = Color("745333")
		model.set_surface_override_material(i, material)
	root.add_child(model)
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	model.free()
	image = image.get_region(image.get_used_rect())
	image.fix_alpha_edges()
	image.resize(roundi(float(size)*image.get_width()/image.get_height()),size,Image.INTERPOLATE_LANCZOS)
	# The fixed camera sees sunlight from the upper left. Keep shaded leaves cool.
	for y in image.get_height():
		for x in image.get_width():
			var leaf := image.get_pixel(x,y)
			var u := float(x)/image.get_width()
			var v := float(y)/image.get_height()
			var exposure := 1.0-smoothstep(0.10,0.58,0.38*u+v)
			var sun := exposure*smoothstep(0.21,0.9,leaf.g)
			var sky := (1.0-sun)*leaf.g
			leaf.r += 0.39*sun-0.115*sky
			leaf.g += 0.19*sun
			leaf.b += 0.14*sun+0.275*sky
			image.set_pixel(x,y,leaf.clamp())
	image.generate_mipmaps()
	var err := ResourceSaver.save(ImageTexture.create_from_image(image),"res://assets/environment/stadium_"+id+".res",ResourceSaver.FLAG_COMPRESS)
	assert(err == OK)
	print(id," ",image.get_size())
