extends SceneTree
## Local contact sheet for comparing existing fall/recovery clips on the real rig.
const MODEL = preload("res://assets/reanimated-char/character-medium.glb")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1600, 1400)
	var world := Node3D.new()
	root.add_child(world)
	var backdrop := WorldEnvironment.new()
	backdrop.environment = Environment.new()
	backdrop.environment.background_mode = Environment.BG_COLOR
	backdrop.environment.background_color = Color("bcdce8")
	backdrop.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	backdrop.environment.ambient_light_color = Color("dfedf2")
	backdrop.environment.ambient_light_energy = 0.25
	world.add_child(backdrop)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 0.65
	sun.shadow_enabled = true
	world.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(35, 35)
	floor_mesh.mesh = plane
	world.add_child(floor_mesh)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 29
	camera.position = Vector3(0, 21, 28)
	world.add_child(camera)
	camera.look_at(Vector3(0, 0, 0))
	camera.current = true
	var clips := ["Death 01", "Death 02", "Lay To Idle", "Crawl Exit", "Kip Up", "Ground Sit Exit"]
	for row in clips.size():
		for column in 4:
			var model := MODEL.instantiate()
			model.scale = Vector3.ONE * 0.48
			model.position = Vector3((column - 1.5) * 4.5, 0, (row - 2.5) * 4.5)
			world.add_child(model)
			var animator: AnimationPlayer = model.find_child("AnimationPlayer", true, false)
			var clip: String = clips[row]
			var time := animator.get_animation(clip).length * column / 3.0
			animator.play(clip, 0.0)
			animator.seek(maxf(0, time - 0.001), true)
			animator.advance(0)
			animator.pause()
			var label := Label3D.new()
			label.text = "%s  %.2fs" % [clip, time]
			label.font_size = 34
			label.pixel_size = 0.012
			label.position = model.position + Vector3(0, 2.4, 0)
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			world.add_child(label)
			var rig: Skeleton3D = model.find_child("Skeleton3D", true, false)
			print(clip, " ", time, " head relative to hip in model axes ", model.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin)) - model.to_local(rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hips")).origin)))
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/push-fall-clips.png")
	world.queue_free()
	await process_frame
	quit()


