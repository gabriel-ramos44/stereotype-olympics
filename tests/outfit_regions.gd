extends SceneTree
## Render deliberately invalid all-red clothing; head/hands must retain the green base.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(256, 256)
	var stage := Node3D.new()
	root.add_child(stage)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color.WHITE
	environment.environment.ambient_light_energy = 1.0
	stage.add_child(environment)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2
	camera.position.z = 3
	stage.add_child(camera)
	var green := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	green.fill(Color.GREEN)
	var red := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	red.fill(Color.RED)
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/characters/facial_expression.gdshader")
	material.set_shader_parameter("skin_texture", ImageTexture.create_from_image(green))
	material.set_shader_parameter("clothing_texture", ImageTexture.create_from_image(red))
	material.set_shader_parameter("use_clothing", true)
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.mesh.size = Vector2(2, 2)
	quad.material_override = material
	stage.add_child(quad)
	await RenderingServer.frame_post_draw
	var rendered := root.get_texture().get_image()
	rendered.save_png("res://tests/outfit-regions.png")
	var side := rendered.get_height()
	var offset := Vector2((rendered.get_width() - side) * .5, 0)
	for uv in [Vector2(.012, .20), Vector2(.618, .20), Vector2(.90, .50), Vector2(.70, .60)]:
		var color := rendered.get_pixelv(Vector2i(offset + uv * side))
		assert(color.g > color.r + .3, "Clothing leaked onto protected head/hand UV: " + str(uv))
	for uv in [Vector2(.3, .9), Vector2(.7, .2), Vector2(.9, .9)]:
		var color := rendered.get_pixelv(Vector2i(offset + uv * side))
		assert(color.r > color.g + .3, "Clothing missing from garment UV: " + str(uv))
	stage.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
