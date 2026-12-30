extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	seed(4321)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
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
	var actors := Node3D.new()
	root.add_child(actors)
	for i in 2:
		var actor = load(["res://assets/characters/surfer15.tscn","res://assets/characters/explorer15.tscn"][i]).instantiate()
		actors.add_child(actor)
		actor.position.x = (i-0.5)*2.32
		actor.rotation_degrees.y = -16
		actor.blink.stop()
		var player: AnimationPlayer = actor.get_node("AnimationPlayer")
		player.advance(0.12)
		player.pause()
	await capture("studio")
	camera.size = 3.12
	camera.position.y = 2.55
	light.rotation_degrees = Vector3(-25,145,0)
	env.ambient_light_energy = 0.32
	await capture("backlight")
	actors.free()
	camera.free()
	light.free()
	root.world_3d.environment = null
	var stage = load("res://scenes/festival_stadium.tscn").instantiate()
	root.add_child(stage)
	stage.process_mode = Node.PROCESS_MODE_DISABLED
	await capture("menu")
	stage.free()
	await grid()
	quit()

func capture(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var file := "res://tests/material-"+label
	if "before" in OS.get_cmdline_user_args():
		assert(img.save_png(file+"-before.png")==OK)
		return
	var old := Image.load_from_file(ProjectSettings.globalize_path(file+"-before.png"))
	assert(old and old.get_size()==img.get_size())
	img.convert(Image.FORMAT_RGB8)
	old.convert(Image.FORMAT_RGB8)
	var pair := Image.create(img.get_width()*2,img.get_height(),false,Image.FORMAT_RGB8)
	pair.blit_rect(old,Rect2i(Vector2i.ZERO,old.get_size()),Vector2i.ZERO)
	pair.blit_rect(img,Rect2i(Vector2i.ZERO,img.get_size()),Vector2i(img.get_width(),0))
	assert(pair.save_png(file+".png")==OK)

func grid() -> void:
	var arena = load("res://scenes/kangaroo_course.tscn").instantiate()
	arena.team_size = 3
	arena.capture_mouse = false
	root.add_child(arena)
	for i in 6:
		await physics_frame
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	arena.player.visual.show()
	var center := Vector3.ZERO
	for actor in arena.actors:
		assert(actor.visual.rig.has_node("Shirt"))
		center += actor.global_position/6.0
	for layer in arena.find_children("*","CanvasLayer",true,false):
		layer.hide()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.fov = 36
	center.y += 1.0
	camera.position = center + Basis(Vector3.UP,arena.initial_yaw)*Vector3(4.9,2.5,-8.4)
	camera.look_at(center)
	await capture("grid")
	var samples := []
	for i in 90:
		var start := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		if i>=20:
			samples.append((Time.get_ticks_usec()-start)/1000.0)
	samples.sort()
	print("Six riders, median ms ",samples[35]," p95 ",samples[66]," draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
