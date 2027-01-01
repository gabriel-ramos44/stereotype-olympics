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
	camera.position = Vector3(0,2,20)
	camera.set_orthogonal(4.85,0.01,60)
	var clips := ["Idle","Overhand Throw","Sprint","Crouch Idle"]
	for i in clips.size():
		var model := preload("res://assets/characters/explorer15.tscn").instantiate()
		root.add_child(model)
		model.position.x = [-4.0,-1.95,1.85,4.14][i]
		model.rotation_degrees.y = [-14,32,-65,145][i]
		model.blink.stop()
		var player: AnimationPlayer = model.get_node("AnimationPlayer")
		player.play(clips[i])
		player.seek(player.current_animation_length*[0.32,0.43,0.28,0.4][i],true)
		player.pause()
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://tests/explorer15-motion.png")==OK)
	print("TEST_RESULT: PASS")
	quit()

