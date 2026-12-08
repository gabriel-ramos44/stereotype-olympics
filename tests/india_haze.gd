extends SceneTree
func _initialize(): call_deferred("run")
func run():
	root.size = Vector2i(640, 360)
	var template = load("res://scenes/courtyard_blockout.tscn").instantiate()
	var environment: Environment
	for child in template.get_children():
		if child is WorldEnvironment: environment = child.environment.duplicate()
	template.free()
	var world := WorldEnvironment.new()
	world.environment = environment
	root.add_child(world)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 2, 0)
	root.add_child(camera)
	camera.current = true
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.15, 0.25, 0.5)
	var centers := [Vector3(-2, 2, -10), Vector3(16, 2, -80)]
	var panels: Array[MeshInstance3D] = []
	for index in range(2):
		var panel := MeshInstance3D.new()
		var mesh := QuadMesh.new()
		mesh.size = Vector2.ONE * (3.0 if index == 0 else 24.0)
		panel.mesh = mesh
		panel.material_override = material
		panel.position = centers[index]
		root.add_child(panel)
		panels.append(panel)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var hazy := root.get_texture().get_image()
	environment.fog_enabled = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var clear := root.get_texture().get_image()
	var changes: Array[float] = []
	for center in centers:
		var pixel := Vector2i(camera.unproject_position(center) * Vector2(hazy.get_size()) / root.get_visible_rect().size)
		var a := hazy.get_pixelv(pixel)
		var b := clear.get_pixelv(pixel)
		changes.append(absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b))
	assert(changes[0] < 0.02, "Fog must preserve nearby gameplay contrast")
	assert(changes[1] > 0.04, "Fog must actually affect remote geometry in the current renderer")
	print("PASS: rendered depth fog preserves near panel; distant panel color difference=", changes[1])
	for panel in panels: panel.queue_free()
	camera.queue_free()
	world.queue_free()
	await create_timer(0.2).timeout
	print("TEST_RESULT: PASS")
	quit(0)
