extends Node3D
## Static scenery. Local +Z faces the canal for each waterfront.
const Contacts = preload("res://scripts/prototypes/knife_step/quay_contacts.gd")
const IRON := "243545"
const PIER_SPACING := 4.5
const LAMP_OFFSET := 0.36
const SLATE := "394858"
const PLINTH := "plinth"
const GRATING := "grating"
const CANAL_STONE := "canal_stone"
const STREET := "street"
const STREET_DEPTH := Vector2(5.4, 2.6)
var canal_stone := ShaderMaterial.new()
var grating := ShaderMaterial.new()
var plinth := ShaderMaterial.new()
const TRIM := "c9b8a1"
const GOLD := "db9f51"
const RED := "c92934"
const LIGHT := "ffda90"
const AMBER := "f7a555"
const LAMP := "fff1be"
const DARK := "243242"
const LIT_STONE := "e59b50"
const GILT := "ffbf53"
const PANE := "pane"
const HONEY := "honey"
const NIGHT := "night"
const PUB := "13443e"
const MASONRY := "masonry"
const OAK := "oak"
const CAST_IRON := "164840"
const BRASS := "bc8c49"
const IVY := ["254836","417044","769446"]
var cargo_wood := ShaderMaterial.new()
const WALL = preload("res://assets/textures/Materials_Stylized_BricksAndPavement/JPEG/Stylized_Bricks_Red_01/Stylized_Bricks_Red_01_basecolor.jpg")
const BRICK_DIR := "res://assets/textures/Materials_Stylized_BricksAndPavement/JPEG/Stylized_Bricks_Red_01/Stylized_Bricks_Red_01_"
var brick := surface(WALL, Color("a98782"), 0.195)
var quay_wall := ShaderMaterial.new()
var cargo_footprints: Array[Rect2] = []
var shallows := ShaderMaterial.new()
var halo := GradientTexture2D.new()
var paving := wet_surface(false)
var boards := wet_surface(true)
var ramp_surface := paving
var batches := {}
var landmarks := {}
var frame := Transform3D.IDENTITY
var skyline: Image

func bind_contacts(actors: Array[CharacterBody3D]) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var contacts := Contacts.new()
	add_child(contacts)
	contacts.bind(actors,[paving,boards,cargo_wood,shallows])

# Four elevations, 40 x 20 metres each. Only the static silhouettes and
# lit panes need recording. The water projects them from the active camera.
func reflect_rect(wall: int, x: float, y: float, w: float, h: float, tint: Color) -> void:
	var rect := Rect2i(roundi((20+x-w*0.5)*12.8), roundi((y-h*0.5)*12.8),
		roundi(w*12.8), roundi(h*12.8)).intersection(Rect2i(0,0,512,256))
	rect.position.x += wall * 512
	skyline.fill_rect(rect,tint)

func wet_surface(timber: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/prototypes/knife_step/wet_quay.gdshader")
	mat.set_shader_parameter("timber", timber)
	mat.set_shader_parameter("spill_map", preload("res://assets/environment/knife_step/quay_spill.res"))
	if not timber:
		mat.set_shader_parameter("bevels",preload("res://assets/environment/knife_step/quay_relief.res"))
	mat.set_shader_parameter("stone", preload("res://assets/textures/street/pavement_albedo.png"))
	mat.set_shader_parameter("relief", preload("res://assets/textures/street/pavement_normal.png"))
	mat.set_shader_parameter("wear", preload("res://assets/textures/street/pavement_roughness.png"))
	return mat

func surface(texture: Texture2D, tint: Color, tiling: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.albedo_color = tint
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * tiling
	mat.roughness = 0.78
	return mat

func box(at: Vector3, size: Vector3, paint: String, roll := 0.0) -> void:
	if not batches.has(paint):
		batches[paint] = []
	var basis := Basis(Vector3.BACK, roll) * Basis.from_scale(size)
	batches[paint].append(frame * Transform3D(basis, at))

func finish_batches() -> void:
	# One draw batch per finish, including the window bars and bridge rivets.
	for paint in batches:
		var mat: Material
		if paint == MASONRY:
			mat = brick
		elif paint == STREET:
			mat = surface(preload("res://assets/textures/street/pavement_albedo.png"), Color("998d87"), 0.26)
			mat.normal_enabled = true
			mat.normal_texture = preload("res://assets/textures/street/pavement_normal.png")
			mat.roughness = 0.54
		elif paint == GRATING:
			grating.shader = preload("res://scripts/prototypes/knife_step/grating.gdshader")
			mat = grating
		elif paint == CANAL_STONE:
			canal_stone.shader = preload("res://scripts/prototypes/knife_step/canal_stone.gdshader")
			mat = canal_stone
		elif paint == PLINTH:
			plinth.shader = preload("res://scripts/prototypes/knife_step/plinth.gdshader")
			mat = plinth
		elif paint == OAK:
			mat = cargo_wood.duplicate()
			mat.set_shader_parameter("frame_board",true)
		elif paint in [PANE,HONEY,NIGHT]:
			mat = ShaderMaterial.new()
			mat.shader = preload("res://scripts/prototypes/knife_step/window.gdshader")
			mat.set_shader_parameter("lit",paint!=NIGHT)
			mat.set_shader_parameter("warmth",0.85 if paint==HONEY else 0.28)
		else:
			mat = StandardMaterial3D.new()
			mat.albedo_color = Color(paint)
			if paint in [CAST_IRON,BRASS]:
				mat.metallic = 0.46
				mat.roughness = 0.36
			if paint in [LIGHT, AMBER, LAMP, GILT, LIT_STONE]:
				mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var cube: PrimitiveMesh = BoxMesh.new()
		if paint in IVY:
			var leaf := SphereMesh.new()
			leaf.radial_segments = 6
			leaf.rings = 3
			leaf.height = 1.0
			cube = leaf
		cube.material = mat
		place_batch(cube,batches[paint])
	batches.clear()
	for mesh in landmarks:
		place_batch(mesh,landmarks[mesh])
	landmarks.clear()

func place_batch(mesh: Mesh, poses: Array) -> void:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = mesh
	group.instance_count = poses.size()
	for i in group.instance_count:
		group.set_instance_transform(i,poses[i])
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = group
	add_child(batch)

func build(deck: float, bridge: float, width: float, bank: float, half_size: Vector2) -> void:
	shallows.shader = preload("res://scripts/prototypes/knife_step/shallows.gdshader")
	brick.normal_enabled = true
	brick.normal_texture = preload(BRICK_DIR+"normalogl.jpg")
	brick.normal_scale = 0.82
	brick.ao_enabled = true
	brick.ao_texture = preload(BRICK_DIR+"ambientocclusion.jpg")
	brick.ao_light_affect = 0.4
	brick.roughness_texture = preload(BRICK_DIR+"roughness.jpg")
	quay_wall.shader = preload("res://scripts/prototypes/knife_step/quay_wall.gdshader")
	quay_wall.set_shader_parameter("brick", WALL)
	quay_wall.set_shader_parameter("height_map", preload(BRICK_DIR+"height.jpg"))
	quay_wall.set_shader_parameter("normal_map", brick.normal_texture)
	quay_wall.set_shader_parameter("cavity", brick.ao_texture)
	quay_wall.set_shader_parameter("roughness", brick.roughness_texture)
	quay_wall.set_shader_parameter("bounds",half_size)
	for mat in [paving, boards]:
		mat.set_shader_parameter("bounds", half_size)
		mat.set_shader_parameter("bridge_center", bridge)
		mat.set_shader_parameter("half_width", width*0.5)
	if DisplayServer.get_name() != "headless":
		paving.set_shader_parameter("contacts",Contacts.floor_mask(cargo_footprints,half_size))
	lighting()
	ironwork(deck, bridge, width, bank, half_size)
	shallows.set_shader_parameter("bounds", half_size)
	shallows.set_shader_parameter("bridge", Vector4(bridge,width*0.5,deck-0.2,bank))
	skyline = Image.create(2048,256,false,Image.FORMAT_RGBA8)
	skyline.fill(Color.TRANSPARENT)
	for wall in 4:
		var distance := half_size.y if wall % 2 == 0 else half_size.x
		var half := half_size.x if wall % 2 == 0 else half_size.y
		frame = Transform3D(Basis(Vector3.UP, -wall * PI / 2), Vector3.ZERO).translated_local(Vector3(0, 0, -distance))
		embankment(half, wall % 2 == 0)
		# Long streets span both corners. Side walks meet them at the wall ends.
		var depth := STREET_DEPTH[wall % 2]
		var span := half + (STREET_DEPTH.y if wall % 2 == 0 else 0.0)
		box(Vector3(0,4.4,-depth*0.5),Vector3(span*2,0.28,depth),STREET)
		ivy(-6.3+0.4*wall,wall+1)
		ivy(7.2-0.48*wall,wall+9)
		if wall % 2 == 0:
			drain()
		for i in range(-3, 4):
			terrace(i * 5.0, 8.3 + posmod(i * 7 + wall * 3, 5) * 0.68, wall)
		if wall == 1:
			clock_tower(-2.5)
		elif wall == 0:
			bus()
		elif wall == 3:
			pub()
		else:
			telephone(-2.4)
			telephone(6.6)
		for x in [-8, 8]:
			lantern(x, 4.6)
	skyline.generate_mipmaps()
	var elevations := ImageTexture.create_from_image(skyline)
	for mat in [shallows,boards,paving]:
		mat.set_shader_parameter("skyline", elevations)
	skyline = null
	channel_grates(half_size.y)
	finish_batches()

func channel_grates(extent: float) -> void:
	var length := extent - 1.95
	var center := (extent + 1.95)*0.5
	for side in [-1,1]:
		frame = Transform3D(Basis(Vector3.UP, PI if side < 0 else 0.0), Vector3.ZERO)
		for edge in [-1,1]:
			box(Vector3(edge*1.33,-0.19,center),Vector3(0.14,0.4,length),GRATING)
		box(Vector3(0,-0.19,1.985),Vector3(2.52,0.39,0.07),GRATING)
		box(Vector3(0,-0.19,extent-0.04),Vector3(2.52,0.39,0.08),GRATING)
		for i in range(-4,5):
			box(Vector3(i*0.252,-0.022,center),Vector3(0.038,0.054,length-0.14),GRATING)
		for i in range(1,36):
			var beam := i % 6 == 0
			box(Vector3(0,-0.066,1.95+length*i/36.0),Vector3(2.54,0.05,0.095 if beam else 0.033),GRATING)
	frame = Transform3D.IDENTITY

func lighting() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var noise := FastNoiseLite.new()
	noise.frequency = 0.016
	noise.fractal_octaves = 5
	var weather := NoiseTexture2D.new()
	weather.seamless = true
	weather.noise = noise
	grating.set_shader_parameter("weather", weather)
	canal_stone.set_shader_parameter("weather", weather)
	plinth.set_shader_parameter("weather", weather)
	cargo_wood.shader = preload("res://scripts/prototypes/knife_step/cargo_wood.gdshader")
	cargo_wood.set_shader_parameter("grain",weather)
	for mat in [boards,paving]:
		mat.set_shader_parameter("noise_map",weather)
	shallows.set_shader_parameter("ripples",weather)
	var dusk := ShaderMaterial.new()
	dusk.shader = preload("res://scripts/prototypes/knife_step/canal_dusk.gdshader")
	dusk.set_shader_parameter("cloud_map", preload("res://assets/environment/knife_step/cloud_bank.res"))
	sky.sky_material = dusk
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a4baff")
	env.ambient_light_energy = 0.39
	env.ambient_light_sky_contribution = 0.0
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43, -54, 0)
	sun.light_energy = 0.49
	sun.light_specular = 0.28
	sun.light_color = Color("bdcfff")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 52.0
	sun.shadow_opacity = 0.86
	add_child(sun)
	var bounce := DirectionalLight3D.new()
	bounce.rotation_degrees = Vector3(-24, 118, 0)
	bounce.light_color = Color("ffb278")
	bounce.light_energy = 0.22
	bounce.light_specular = 0.14
	add_child(bounce)
	halo.width = 128
	halo.height = 128
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(1, 0.5)
	halo.gradient = Gradient.new()
	halo.gradient.offsets = PackedFloat32Array([0, 0.17, 0.5, 1])
	halo.gradient.colors = PackedColorArray([Color("fff3bdcc"), Color("ffbc5f80"), Color("ff913325"), Color("ff812000")])

func glow(at: Vector3, diameter: float, strength: float) -> void:
	var sprite := Sprite3D.new()
	sprite.texture = halo
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.modulate.a = strength
	sprite.pixel_size = diameter / halo.width
	sprite.position = frame * at
	add_child(sprite)

func cargo(at: Vector3, size: Vector3) -> void:
	var span := Vector2(size.x,size.z)
	cargo_footprints.append(Rect2(Vector2(at.x,at.z)-span*0.5,span))
	for side in [-1, 1]:
		for turn in [0, 1]:
			var width := size.x if turn == 0 else size.z
			var depth := size.z if turn == 0 else size.x
			frame = Transform3D(Basis(Vector3.UP, turn * PI / 2), at)
			var z: float = side * depth / 2
			for edge in [-1, 1]:
				box(Vector3(edge*(width/2-0.08),0,z),Vector3(0.16,size.y-0.31,0.074),OAK)
				box(Vector3(0,edge*(size.y/2-0.08),z),Vector3(width,0.16,0.08),OAK)
				if turn == 0:
					box(Vector3(edge*(width/2-0.08),size.y/2-0.01,z-side*0.08),Vector3(0.16,0.038,0.16),OAK)
			var rim := Vector3(0,size.y/2-0.01,z-side*0.08)
			box(rim,Vector3(width-0.32,0.038,0.16),OAK)
	frame = Transform3D.IDENTITY

func ivy(x: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for strand in range(-3,4):
		var length := rng.randi_range(4,10)-absi(strand)
		var origin := Vector3(x+strand*0.18,4.58,0.22)
		for j in length:
			var point := origin+Vector3(0.06*sin(j+strand),-j*0.106,0.045*cos(j*2.5))
			var scale_leaf := rng.randf_range(0.85,1.17)*(1.0-0.38*j/length)
			var tone := rng.randi_range(0,2) if j<3 else rng.randi_range(0,1)
			box(point,Vector3(0.22,0.31,0.15)*scale_leaf,IVY[tone],rng.randf_range(-1.2,1.2))

func ironwork(deck: float, bridge: float, width: float, bank: float, half_size: Vector2) -> void:
	# Broad return from the two banks. Keep these below face height and
	# diffuse so the wet surfaces don't acquire extra specular highlights.
	for side in [-1,1]:
		var reflected := OmniLight3D.new()
		reflected.position = Vector3(side*2.5,1.32,bridge+side*1.65)
		reflected.light_color = Color("ffdfc4")
		reflected.light_energy = 0.86
		reflected.light_specular = 0.0
		reflected.omni_attenuation = 0.48
		reflected.omni_range = 6.2
		add_child(reflected)
	for side in [-1, 1]:
		var z: float = bridge + side * width / 2
		box(Vector3(0, deck - 0.19, z), Vector3(bank * 2, 0.33, 0.09), CAST_IRON)
		box(Vector3(0,deck-0.046,z),Vector3(bank*2,0.09,0.16),CAST_IRON)
		box(Vector3(0,deck-0.32,z),Vector3(bank*2,0.025,0.13),BRASS)
		box(Vector3(0, deck - 0.37, z), Vector3(bank * 2, 0.06, 0.15), IRON)
		for i in range(-18, 19):
			box(Vector3(i * 0.5, deck - 0.17, z), Vector3(0.052, 0.055, 0.13), BRASS, PI/4)
		for i in range(-3, 4):
			box(Vector3(i * 2.6, deck - 0.2, z), Vector3(0.16, 0.36, 0.16), CAST_IRON)
			for h in [0.095,0.28]:
				box(Vector3(i*2.6,deck-h,z),Vector3(0.24,0.045,0.2),BRASS)
		for i in range(-2,3):
			box(Vector3(i*0.6,0.008,side*1.9),Vector3(0.59,0.016,0.1),CANAL_STONE)
		for lane in [-1, 1]:
			var length := (half_size.y - 1.95) / 15
			for i in 15:
				box(Vector3(lane * 1.42, 0.015, side * (1.95 + (i + 0.5) * length)), Vector3(0.18, 0.03, length - 0.02), CANAL_STONE)
		for i in range(-3, 4):
			box(Vector3(i * 2.6, deck - 0.17, z + side * 0.10), Vector3(0.08, 0.14, 0.04), LIGHT)
			glow(Vector3(i * 2.6, deck - 0.17, z + side * 0.15), 0.55, 0.6)
		for i in range(-3, 4):
			box(Vector3(side * bank, 1.35, i * 1.13), Vector3(0.09, 2.7, 0.14), IRON)
	for i in range(-3,4):
		box(Vector3(i*2.6,deck-0.31,bridge),Vector3(0.15,0.14,width),CAST_IRON)

func drain() -> void:
	# Stone voussoirs follow the arch, with a recessed iron grille behind.
	box(Vector3(0, 0.47, 0.1), Vector3(2.7, 0.94, 0.04), "0d1420")
	# Recessed lights behind the bars, visible down the axis of the canal.
	for side in [-1,1]:
		box(Vector3(side*0.52,0.23,0.124),Vector3(0.12,0.34,0.006),AMBER)
		glow(Vector3(side*0.52,0.22,0.23),1.72,1.0)
	for i in range(-13, 14):
		var x := i * 0.1
		var rise := sqrt(1.35 * 1.35 - x * x)
		box(Vector3(x, 0.93 + rise / 2, 0.1), Vector3(0.101, rise, 0.04), "0d1420")
	for i in 17:
		var angle := (i + 0.5) * PI / 17
		var key := i == 8
		box(Vector3(1.44 * cos(angle), 0.94 + 1.44 * sin(angle), 0.12), Vector3(0.43 if key else 0.31, 0.26, 0.26), CANAL_STONE, angle)
	for i in range(-6, 7):
		var x := i * 0.2
		var height := 0.94 + sqrt(1.35 * 1.35 - x * x)
		box(Vector3(x, height / 2, 0.14), Vector3(0.065, height, 0.07), SLATE)
	for y in [0.4, 1.06]:
		box(Vector3(0, y, 0.17), Vector3(2.58, 0.085, 0.06), IRON)
	for edge in [-1, 1]:
		box(Vector3(edge * 1.44, 0.47, 0.11), Vector3(0.31, 0.94, 0.26), CANAL_STONE)
		box(Vector3(edge * 1.44, 0.92, 0.12), Vector3(0.42, 0.13, 0.28), CANAL_STONE)
		for rail in [-0.24, 0.24]:
			box(Vector3(edge * 3 + rail, 2.2, 0.12), Vector3(0.075, 4.4, 0.075), IRON)
		for rung in 13:
			box(Vector3(edge * 3, 0.22 + rung * 0.33, 0.12), Vector3(0.5, 0.055, 0.06), "74604a")

func embankment(half: float, has_drain: bool) -> void:
	box(Vector3(0, 4.48, 0), Vector3(half * 2, 0.19, 0.4), TRIM)
	box(Vector3(0, 0.36, 0), Vector3(half * 2, 0.72, 0.12), PLINTH)
	box(Vector3(0, 0.72, 0.045), Vector3(half * 2, 0.1, 0.095), IRON)
	box(Vector3(0, 4.12, 0.045), Vector3(half * 2, 0.09, 0.1), "77584a")
	for i in range(-2, 3):
		var x := i * PIER_SPACING
		var above_drain := i == 0 and has_drain
		box(Vector3(x, 3.55 if above_drain else 2.3, 0), Vector3(0.34, 1.9 if above_drain else 4.4, 0.18), MASONRY)
		for h in [2.65 if above_drain else 0.8, 4.18]:
			box(Vector3(x, h, 0.05), Vector3(0.46, 0.2, 0.21), TRIM)
		if abs(i) == 1:
			lantern(x, 2.1)
			box(Vector3(x, 2.48, 0.1), Vector3(0.23, 0.61, 0.16), IRON)
			box(Vector3(x, 2.48, 0.19), Vector3(0.12, 0.13, 0.055), GOLD)
	for i in range(1 - int(half * 2), int(half * 2)):
		box(Vector3(i * 0.5, 4.96, -0.1), Vector3(0.045, 0.83, 0.045), IRON)
	box(Vector3(0, 5.39, -0.1), Vector3(half * 2, 0.07, 0.07), IRON)

func landmark(mesh: Mesh, pose: Transform3D) -> void:
	if not landmarks.has(mesh):
		landmarks[mesh] = []
	landmarks[mesh].append(pose)

func lantern(x: float, y: float) -> void:
	var z := -0.18 if y > 4 else LAMP_OFFSET
	if y < 4:
		box(Vector3(x,y+0.35,0.23),Vector3(0.13,0.13,0.32),IRON)
		box(Vector3(x,y+1.12,0.23),Vector3(0.11,0.1,0.32),IRON)
	landmark(preload("res://assets/environment/knife_step/lantern.res"),frame.translated_local(Vector3(x,y,z)))
	glow(Vector3(x,y+1.7,z+0.38),4.05,1.0)
	var light := OmniLight3D.new()
	light.position = frame * Vector3(x, y + 1.6, z + 0.81)
	light.light_color = Color("ffad52")
	light.omni_range = 7.8 if y < 4 else 7.0
	light.omni_attenuation = 1.02
	light.light_specular = 0.22
	light.light_energy = 4.3 if y < 4 else 1.9
	add_child(light)

func terrace(x: float, height: float, wall: int) -> void:
	var z := -STREET_DEPTH[wall % 2]
	var style := posmod(int(x) + wall, 4)
	var paint: String = [MASONRY, "917567", MASONRY, "6e6566"][style]
	reflect_rect(wall,x,height*0.5,5,height,Color("563849") if paint == MASONRY else Color("394465"))
	reflect_rect(wall,x,height+0.45,4.95,0.9,Color("222942"))
	reflect_rect(wall,x-1.58,height+1.1,0.85,1.9,Color("482e42"))
	box(Vector3(x, height / 2 + 2, z - 2), Vector3(4.98, height - 4, 4), paint)
	box(Vector3(x, height, z - 1.9), Vector3(5.12, 0.24, 4.4), TRIM)
	box(Vector3(x + 2.33, height / 2 + 2, z + 0.09), Vector3(0.088, height - 4, 0.1), IRON)
	box(Vector3(x, height - 0.22, z + 0.11), Vector3(5, 0.1, 0.12), IRON)
	for i in range(-4, 5):
		box(Vector3(x + i * 0.51, height - 0.12, z + 0.12), Vector3(0.16, 0.21, 0.22), TRIM)
	if style == 0 or style == 3:
		for course in 10:
			box(Vector3(x, height + 0.08 + course * 0.145, z - 1.98), Vector3(5.0 - course * 0.49, 0.15, 4), paint)
		for side in [-1, 1]:
			box(Vector3(x + side * 1.27, height + 0.82, z - 1.9), Vector3(3.06, 0.18, 4.42), SLATE, -side * 0.53)
		box(Vector3(x, height + 0.67, z + 0.04), Vector3(0.71, 0.56, 0.1), IRON)
		for slat in 3:
			box(Vector3(x, height + 0.5 + slat * 0.15, z + 0.11), Vector3(0.62, 0.06, 0.09), TRIM)
	else:
		box(Vector3(x, height + 0.49, z - 1.95), Vector3(4.95, 0.86, 3.8), SLATE)
		box(Vector3(x, height + 0.94, z - 1.95), Vector3(5.02, 0.12, 3.9), IRON)
	box(Vector3(x - 1.58, height + 1.1, z - 1.2), Vector3(0.85, 1.9, 0.8), MASONRY)
	box(Vector3(x - 1.58, height + 2.01, z - 1.2), Vector3(0.97, 0.16, 0.92), TRIM)
	for dx in [-1.8, -1.37]:
		box(Vector3(x + dx, height + 2.13, z - 1.2), Vector3(0.25, 0.41, 0.33), "aa6650")
	for row in 3:
		var y := height - 1.42 - row * 2.26
		if y < 5.1:
			continue
		for col in range(-1, 2):
			var u := x + col * 1.45
			var lit := posmod(roundi(x/5.0)*7 + col * 2 + row*3 + wall, 7) < 4
			box(Vector3(u, y, z), Vector3(1.02, 1.62, 0.12), DARK)
			var tint := AMBER if posmod(col + row + wall, 3) == 1 else LIGHT
			reflect_rect(wall,u,y,0.85,1.43,Color(tint) if lit else Color("213058"))
			var glass := HONEY if tint==AMBER else PANE
			box(Vector3(u, y, z + 0.068), Vector3(0.85, 1.43, 0.04), glass if lit else NIGHT)
			box(Vector3(u, y + 0.825, z + 0.06), Vector3(1.13, 0.115, 0.18), TRIM)
			if lit:
				box(Vector3(u, y + 0.57, z + 0.098), Vector3(0.86, 0.27, 0.018), "9b6341")
				glow(Vector3(u, y, z + 0.26), 3.55, 0.52)
			if row == 0 and style == 2:
				for side in [-1,1]:
					box(Vector3(u+side*0.505,y,z+0.09),Vector3(0.11,1.66,0.17),TRIM)
				box(Vector3(u,y+0.93,z+0.08),Vector3(0.28,0.17,0.22),TRIM)
			if style == 1 and row == 0:
				box(Vector3(u, y - 0.31, z + 0.28), Vector3(1.12, 0.05, 0.06), IRON)
				for bar in range(-3, 4):
					box(Vector3(u + bar * 0.16, y - 0.56, z + 0.28), Vector3(0.03, 0.52, 0.04), IRON)
			box(Vector3(u, y, z + 0.11), Vector3(0.045, 1.45, 0.05), IRON)
			box(Vector3(u, y + 0.16, z + 0.11), Vector3(0.88, 0.065, 0.04), IRON)
			box(Vector3(u, y - 0.82, z + 0.06), Vector3(1.16, 0.12, 0.29), TRIM)
			if row == 1 and (style + col + wall) % 3 == 0:
				box(Vector3(u,y-0.68,z+0.24),Vector3(1.08,0.24,0.33),"704033")
				for i in range(-2,3):
					var bud := Vector3(u+i*0.19,y-0.52+0.055*cos(i*4.0),z+0.3)
					box(bud,Vector3(0.26,0.25,0.29),"367449",i*0.7)
					box(bud+Vector3(0,0.11,0.12),Vector3(0.12,0.12,0.12),"f07065" if i%2 else "e8b052",i)

func round_piece(at: Vector3, radius: float, top: float, height: float, paint: String, upright := false) -> void:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 8 if upright else 32
	mesh.bottom_radius = radius
	mesh.top_radius = top
	mesh.height = height
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(paint)
	if paint == LIGHT:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = mat
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	var rotation_basis := Basis.IDENTITY if upright else Basis(Vector3.RIGHT, PI / 2)
	piece.transform = frame * Transform3D(rotation_basis, at)
	add_child(piece)

func clock_tower(x: float) -> void:
	var base := frame
	frame = frame.translated_local(Vector3(x, 0, -9.0)).scaled_local(Vector3.ONE*1.17)
	reflect_rect(1,x,14.8,4.0,9.4,Color("845937"))
	reflect_rect(1,x,16.2,3.0,3.0,Color(LIGHT))
	box(Vector3(0, 8, 0), Vector3(3.35, 16, 3.35), "ac8863")
	for corner in [-1, 1]:
		for depth in [-1, 1]:
			box(Vector3(corner * 1.64, 8, depth * 1.64), Vector3(0.31, 16.6, 0.31), TRIM)
			round_piece(Vector3(corner * 1.64, 16.8, depth * 1.64), 0.28, 0, 1.35, IRON, true)
	for level in [11.8, 12.1, 15.6, 16.0]:
		box(Vector3(0, level, 0), Vector3(3.95, 0.19, 3.95), GILT if level == 15.6 else LIT_STONE)
	for face in 4:
		for i in range(-3, 4):
			box(Vector3(i * 0.4, 9.0, 1.7), Vector3(0.19, 5.3, 0.09), "624b42")
			box(Vector3(i*0.4,10.58,1.76),Vector3(0.095,1.87,0.06),LIT_STONE)
		for i in range(-3,4):
			box(Vector3(i*0.43,16.26,1.76),Vector3(0.18,0.39,0.15),GILT)
		# Fit the ribs to the octagonal roof between the two cornices.
		for side in [-1,1]:
			var foot := Vector3(side*0.84,16.04,2.09)
			var tip := Vector3(side*0.36,18.0,0.92)
			var axis := tip-foot
			var original := frame
			frame = frame.translated_local((foot+tip)*0.5).rotated_local(Vector3.UP,side*PI/8)
			frame = frame.rotated_local(Vector3.RIGHT,-axis.angle_to(Vector3.UP))
			box(Vector3.ZERO,Vector3(0.085,axis.length(),0.085),GOLD)
			frame = original
		for side in [-1,1]:
			box(Vector3(side*1.67,13.85,1.82),Vector3(0.14,4.5,0.14),LIT_STONE)
			box(Vector3(side*1.67,16.4,1.64),Vector3(0.22,0.18,0.3),GILT)
		for i in range(-2,3):
			box(Vector3(i*0.35,18.4,0.87),Vector3(0.21,0.64,0.07),LIGHT)
			box(Vector3(i*0.35,18.73,0.87),Vector3(0.16,0.16,0.07),GILT,PI/4)
		round_piece(Vector3(0, 13.85, 1.7), 1.62, 1.62, 0.18, IRON)
		round_piece(Vector3(0, 13.85, 1.82), 1.4, 1.4, 0.09, LIGHT)
		for i in 32:
			var theta := i * TAU / 32
			box(Vector3(sin(theta)*1.49,13.85+cos(theta)*1.49,1.82),Vector3(0.30,0.085,0.06),GILT,-theta)
		for i in 12:
			var angle := i * PI / 6
			box(Vector3(sin(angle) * 1.17, 13.85 + cos(angle) * 1.17, 1.89), Vector3(0.09, 0.28, 0.05), IRON, -angle)
		box(Vector3(0.43, 14.11, 1.94), Vector3(0.105, 1.1, 0.05), IRON, -1.04)
		box(Vector3(-0.29, 14.05, 1.94), Vector3(0.13, 0.84, 0.05), IRON, 0.96)
		box(Vector3(0,13.85,1.98),Vector3(0.23,0.23,0.08),IRON,PI/4)
		glow(Vector3(0,13.85,2.02),5.8,0.32)
		frame = frame.rotated_local(Vector3.UP, PI / 2)
	round_piece(Vector3(0, 17, 0), 2.32, 0.98, 2.05, "27474b", true)
	box(Vector3(0,18.4,0),Vector3(1.68,0.94,1.68),IRON)
	for level in [18.0,18.84]:
		box(Vector3(0,level,0),Vector3(2.13,0.13,2.13),GILT)
	round_piece(Vector3(0, 20, 0), 1.24, 0, 2.65, "27474b", true)
	box(Vector3(0, 21.4, 0), Vector3(0.12, 1.45, 0.12), GILT)
	frame = base

func signboard(at: Vector3, words: String, pixels: float, ink := Color("ffe7ad")) -> void:
	var label := Label3D.new()
	label.text = words
	label.transform = frame.translated_local(at)
	label.font_size = 64
	label.pixel_size = pixels
	label.modulate = ink
	label.outline_size = 0
	add_child(label)

func pub() -> void:
	box(Vector3(0, 6.5, -1.45), Vector3(10, 4.4, 2.3), PUB)
	box(Vector3(0, 8.76, -1.34), Vector3(10.4, 0.21, 2.9), IRON)
	for post in range(-4, 4):
		var x := (post + 0.5) * 1.36
		box(Vector3(x, 6.06, -0.075), Vector3(0.17, 2.68, 0.25), PUB)
		for y in [4.92, 7.24]:
			box(Vector3(x, y, -0.05), Vector3(0.26, 0.15, 0.31), GOLD)
	for i in range(-3, 4):
		var x := i * 1.36
		box(Vector3(x, 6.04, -0.24), Vector3(1.09, 2.28, 0.1), PANE if i % 2 else HONEY)
		box(Vector3(x, 7.06, -0.16), Vector3(1.15, 0.24, 0.15), "792e39")
		if i != 0:
			box(Vector3(x, 5.23, 0), Vector3(1.13, 0.26, 0.42), "704033")
			for flower in range(-2, 3):
				var stem := Vector3(x + flower * 0.2, 5.42, 0.085)
				box(stem, Vector3(0.22, 0.19, 0.21), "367449", flower * 0.28)
				box(stem + Vector3(0, 0.095, 0.09), Vector3(0.13, 0.15, 0.13), "f07065" if flower % 2 else "e8b052", flower)
		for row in [-1, 0, 1]:
			box(Vector3(i * 1.36, 6.2 + row * 0.5, -0.15), Vector3(1.16, 0.07, 0.1), PUB)
		box(Vector3(i * 1.36, 6.04, -0.15), Vector3(0.07, 2.32, 0.1), PUB)
	for h in [7.42, 8.57]:
		box(Vector3(0, h, -0.15), Vector3(10.2, 0.12, 0.28), GOLD)
	signboard(Vector3(0, 8, -0.12), tr("PUBLIC HOUSE"), 0.010)

func telephone(x: float) -> void:
	var base := frame
	frame = frame.translated_local(Vector3(x,4.54,-1.21)).rotated_local(Vector3.UP,0.16)
	landmark(preload("res://assets/environment/knife_step/kiosk.res"),frame)
	for side in [-1,0,1]:
		var face := frame
		frame = frame.rotated_local(Vector3.UP,side*PI/2)
		signboard(Vector3(0,2.52,0.65),tr("TELEPHONE"),0.0024,Color(IRON))
		frame = face
	glow(Vector3(0,1.67,0.71),2.6,0.3)
	frame = base

func bus() -> void:
	var base := frame
	var coach := frame.translated_local(Vector3(-0.45,4.54,-2.48)).rotated_local(Vector3.UP,0.145)
	frame = coach
	landmark(preload("res://assets/environment/knife_step/omnibus.res"),frame)
	signboard(Vector3(0.88,2.48,1.31),tr("15    NIGHT BUS"),0.0065)
	for side in [-1,1]:
		frame = coach.rotated_local(Vector3.UP,side*PI/2)
		signboard(Vector3(0,2.53,4.855),tr("15"),0.007)
		if side < 0:
			for x in [-0.73,0.73]:
				glow(Vector3(x,0.884,5.31),1.6,0.88)
	frame = base
	telephone(6)
