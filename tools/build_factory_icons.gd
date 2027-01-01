extends SceneTree
## Renders the HUD icons from the same models that are on the belt, with the dark outline of the other indicators.
## Needs rendering: --script tools/build_factory_icons.gd, after tools/build_factory_art.gd.
const Kit = preload("res://scripts/prototypes/factory/kit.gd")
const Forge = preload("res://tools/build_factory_forge.gd")
const COLORS = preload("res://scripts/minigames/japan_subway/subway_ticket.gd").RINGS
const INK := Color("192c46")
const CELL := 128
const SCALE := 3
const BORDER := 8

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var stage := SubViewport.new()
	stage.size = Vector2i.ONE * CELL * SCALE
	stage.transparent_bg = true
	stage.own_world_3d = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("e6eeff")
	world.environment.ambient_light_energy = 0.7
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-56, -34, 0)
	sun.light_energy = 0.85
	stage.add_child(sun)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.rotation_degrees.x = -50
	camera.position = camera.basis.z * 5.0
	stage.add_child(camera)
	var atlas := Image.create(CELL * 6, CELL * 2, false, Image.FORMAT_RGBA8)
	# Five parts, and below them a box in the colour of each player.
	for cell in 11:
		var item := Kit.part(cell) if cell < 5 else Kit.box(COLORS[cell - 5])
		if cell >= 5:
			item.rotation.y = 0.35
		stage.add_child(item)
		var flat := Rect2()
		var solid := item.mesh.get_faces()
		for i in solid.size():
			var seen: Vector3 = camera.basis.inverse() * (item.basis * solid[i])
			flat = Rect2(Vector2(seen.x, seen.y), Vector2.ZERO) if i == 0 else flat.expand(Vector2(seen.x, seen.y))
		camera.position = camera.basis.z * 5.0 + camera.basis.x * flat.get_center().x + camera.basis.y * flat.get_center().y
		camera.size = maxf(flat.size.x, flat.size.y) * CELL / (CELL - 2.0 * BORDER - 4.0)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		atlas.blit_rect(outlined(stage.get_texture().get_image()), Rect2i(0, 0, CELL, CELL), Vector2i(cell % 5 if cell < 5 else cell - 5, 0 if cell < 5 else 1) * CELL)
		stage.remove_child(item)
		item.free()
	atlas.generate_mipmaps()
	print("BUILT icons ", ResourceSaver.save(ImageTexture.create_from_image(atlas), Kit.MODELS + "icons.res", ResourceSaver.FLAG_COMPRESS))
	quit()

func outlined(large: Image) -> Image:
	large.convert(Image.FORMAT_RGBA8)
	large.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
	var result := Image.create(CELL, CELL, false, Image.FORMAT_RGBA8)
	for y in CELL:
		for x in CELL:
			var cover := 0.0
			for dy in range(-BORDER, BORDER + 1):
				for dx in range(-BORDER, BORDER + 1):
					var at := Vector2i(x + dx, y + dy)
					if at.x < 0 or at.y < 0 or at.x >= CELL or at.y >= CELL:
						continue
					var near := clampf(BORDER - Vector2(dx, dy).length() + 0.5, 0.0, 1.0)
					if near > cover:
						cover = maxf(cover, minf(near, large.get_pixelv(at).a))
			var own := large.get_pixel(x, y)
			result.set_pixel(x, y, Color(INK.lerp(Color(own, 1.0), own.a), cover))
	return result
