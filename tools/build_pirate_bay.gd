extends SceneTree
## Builds the meshes of the pirate bay and one finished map per number of players.
## Run with --headless --path . --script tools/build_pirate_bay.gd [-- props] to skip the maps.
const Bay = preload("res://scripts/prototypes/pirates/bay.gd")
const Clay = preload("res://tools/build_pirate_clay.gd")
const Props = preload("res://tools/build_pirate_props.gd")
const Assets = preload("res://tools/kangaroo_coast_assets.gd")
const SHADERS := "res://scripts/prototypes/pirates/"
const OUT := "res://assets/environment/pirate_bay/"
const BED_SIZE := 180.0
const BED_PIXELS := 384
## Degrees around the bay.
const OPEN_SEA := 246.0
const VILLAGE := 160.0
const LAND := 130.0
var relief := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()
var noise_map: Texture2D
var stone: ShaderMaterial
var shore: ShaderMaterial
var dressed: ShaderMaterial
var leaves: ShaderMaterial
var bay: Bay
var root_node: Node3D

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	relief.seed = 7
	relief.frequency = 0.03
	noise_map = keep(water_noise(), "noise.res")
	stone = material("stone", "stone.res")
	shore = material("shore", "shore.res")
	dressed = material("prop", "dressed.res")
	dressed.set_shader_parameter("dust", 1.0)
	dressed.set_shader_parameter("stain", 0.03)
	dressed.set_shader_parameter("sea_light", 0.35)
	keep(dressed, "dressed.res")
	leaves = ShaderMaterial.new()
	leaves.shader = load(SHADERS + "leaves.gdshader")
	leaves.set_shader_parameter("leaf_mask", load(Assets.DIRECTORY + "Leaves_TwistedTree_C.png"))
	leaves = keep(leaves, "leaves.res")
	var props := Props.new()
	for item: Array in props.small():
		keep(item[1], item[0] + ".res")
		print("SHOT ", item[0], " triangles=", item[1].surface_get_array_index_len(0) / 3)
	if not OS.get_cmdline_user_args().has("props"):
		for count in range(2, 7):
			build(count, props)
	print("TEST_RESULT: PASS")
	quit()

func keep(resource: Resource, name: String) -> Resource:
	assert(ResourceSaver.save(resource, OUT + name, ResourceSaver.FLAG_COMPRESS) == OK)
	resource.take_over_path(OUT + name)
	return resource

func material(shader: String, name: String) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load(SHADERS + shader + ".gdshader")
	made.set_shader_parameter("noise_map", noise_map)
	return keep(made, name)

func water_noise() -> ImageTexture:
	var dice := RandomNumberGenerator.new()
	dice.seed = 77341
	var lattice := PackedFloat32Array()
	for i in 1024:
		lattice.append(dice.randf())
	var image := Image.create(256, 256, false, Image.FORMAT_L8)
	for y in 256:
		for x in 256:
			var cell := Vector2i(x / 8, y / 8)
			var f := Vector2(x % 8, y % 8) / 8.0
			f = f * f * (Vector2(3, 3) - 2.0 * f)
			var a := lerpf(lattice[cell.y * 32 + cell.x], lattice[cell.y * 32 + (cell.x + 1) % 32], f.x)
			var b := lerpf(lattice[((cell.y + 1) % 32) * 32 + cell.x], lattice[((cell.y + 1) % 32) * 32 + (cell.x + 1) % 32], f.x)
			var value := lerpf(a, b, f.y)
			image.set_pixel(x, y, Color(value, value, value))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func sector(turn: float, centre: float, half: float, soft: float) -> float:
	return 1.0 - smoothstep(half, half + soft, absf(rad_to_deg(angle_difference(turn, deg_to_rad(centre)))))

static func polar(turn: float, distance: float) -> Vector3:
	return Vector3(cos(turn), 0, sin(turn)) * distance

## Height of the land at an angle and a distance inland from the shore circle.
func ground(turn: float, inland: float) -> float:
	if inland <= 0.0:
		return inland * 0.34
	var at := polar(turn, bay.radius + inland)
	var rough := relief.get_noise_2d(at.x, at.z)
	var beach := 1.25 * (1.0 - exp(-inland * 0.11))
	var open := sector(turn, OPEN_SEA, 36.0, 13.0)
	var bar := beach if inland < 7.0 else lerpf(beach, -7.0, smoothstep(7.0, 30.0, inland))
	if open >= 1.0:
		return bar
	var village := sector(turn, VILLAGE, 25.0, 12.0)
	var start := 15.0 + 2.2 * sin(turn * 5.0) + 1.4 * sin(turn * 11.0 + 1.0) + rough * 3.0
	var tall := 9.0 + 3.6 * sin(turn * 3.0 + 0.4) + 2.4 * sin(turn * 7.0 + 1.0)
	var cliff := tall * (0.52 * smoothstep(start, start + 2.8, inland) + 0.48 * smoothstep(start + 6.0, start + 9.0, inland))
	var terrace := 1.5 * smoothstep(11.0, 17.0, inland) + 3.0 * smoothstep(29.0, 37.0, inland)
	var hills := smoothstep(28.0, 100.0, inland) * (17.0 + 9.0 * sin(turn * 2.0 + 0.5) + 6.0 * sin(turn * 5.0) + rough * 16.0)
	var land := beach + lerpf(cliff, terrace, village) + hills + rough * 1.6 * smoothstep(12.0, 20.0, inland) * (1.0 - village * 0.8)
	return lerpf(land, bar, open)

func standing(degrees: float, along: float, inland: float) -> Vector3:
	var turn := deg_to_rad(degrees) + along / (bay.radius + inland)
	return polar(turn, bay.radius + inland) + Vector3.UP * ground(turn, inland)

func inland_of(at: Vector3) -> float:
	return Vector2(at.x, at.z).length() - bay.radius

func build(count: int, props: Props) -> void:
	bay = Bay.new(count)
	rng.seed = 90 + count
	root_node = Node3D.new()
	root_node.name = "Bay%d" % count
	terrain()
	rocks(props)
	village(props)
	plants(props)
	root_node.set_meta("bed", keep(bed(), "bed_%d.res" % count))
	for node in root_node.find_children("*", "", true, false):
		node.owner = root_node
	var packed := PackedScene.new()
	assert(packed.pack(root_node) == OK)
	assert(ResourceSaver.save(packed, OUT + "bay_%d.scn" % count, ResourceSaver.FLAG_COMPRESS) == OK)
	print("SHOT map ", count, " nodes=", root_node.get_child_count())
	root_node.free()

func add(label: String, mesh: Mesh, finish: Material, at := Transform3D.IDENTITY, shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.transform = at
	node.material_override = finish
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root_node.add_child(node)
	return node

## Ring of land in eight pieces, finer near the water.
func terrain() -> void:
	const AROUND := 288
	var steps := PackedFloat32Array([-3.0, -1.2, 0.0, 1.0, 2.2, 3.6, 5.2, 7.0, 9.0, 11.0, 12.5])
	while steps[-1] < 30.0:
		steps.append(steps[-1] + 0.85)
	while steps[-1] < LAND:
		steps.append(steps[-1] * 1.13)
	for piece in 8:
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var faces := PackedInt32Array()
		var wide := AROUND / 8
		for i in wide + 1:
			var turn := TAU * (piece * wide + i) / AROUND
			for inland in steps:
				points.append(polar(turn, bay.radius + inland) + Vector3.UP * ground(turn, inland))
				var side := 0.5 / (bay.radius + inland)
				var out := polar(turn, 1.0)
				var along := Vector3(-out.z, 0, out.x)
				var rise := ground(turn, inland + 0.4) - ground(turn, inland - 0.4)
				var lean := ground(turn + side, inland) - ground(turn - side, inland)
				normals.append((Vector3.UP - out * rise / 0.8 - along * lean).normalized())
				uvs.append(Vector2(inland, turn))
		var rows := steps.size()
		for i in wide:
			for j in rows - 1:
				var a := i * rows + j
				faces.append_array([a, a + 1, a + rows, a + 1, a + rows + 1, a + rows])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = faces
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		add("Land%d" % piece, mesh, shore)

## The visible outline stays within a few centimetres of the circle that stops boats and shots.
func rocks(props: Props) -> void:
	var groups := {}
	for i in bay.rocks.size():
		var rock: Dictionary = bay.rocks[i]
		var key := "rock_%d_%d" % [roundi(rock.radius * 10), i % 2]
		if not groups.has(key):
			groups[key] = {"places": [], "rock": rock, "shape": i}
		groups[key].places.append(Transform3D(Basis(Vector3.UP, i * 2.4), rock.at))
	for key: String in groups:
		var group: Dictionary = groups[key]
		var mesh: Mesh
		if ResourceLoader.exists(OUT + key + ".res") and has_meta(key):
			mesh = load(OUT + key + ".res")
		else:
			mesh = keep(props.sea_rock(group.rock.radius, group.rock.height, group.shape), key + ".res")
			set_meta(key, true)
		instances(key, mesh, stone, group.places)

func instances(label: String, mesh: Mesh, finish: Material, places: Array) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	var buffer := PackedFloat32Array()
	var bounds: AABB = places[0] * mesh.get_aabb()
	for place: Transform3D in places:
		for axis in 3:
			buffer.append_array([place.basis.x[axis], place.basis.y[axis], place.basis.z[axis], place.origin[axis]])
		bounds = bounds.merge(place * mesh.get_aabb())
	many.buffer = buffer
	many.custom_aabb = bounds
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.multimesh = many
	node.material_override = finish
	root_node.add_child(node)

## Faces the water: local -Z points to the centre of the bay.
func facing(degrees: float, along: float, inland: float, turn := 0.0) -> Transform3D:
	var at := standing(degrees, along, inland)
	return Transform3D(Basis(Vector3.UP, atan2(at.x, at.z) + turn), at)

func village(props: Props) -> void:
	var clay := Clay.new()
	var walls := [Color("ead9bd"), Color("e2b48c"), Color("8fb9ae"), Color("f0e6d2"), Color("d99a78"), Color("e5c98f")]
	var doors := [Color("2f7f86"), Color("b4533a"), Color("3d6b8c"), Color("7a4a2c")]
	var places := [[-24, 19, 0.15, 0], [-15.5, 17.5, -0.1, 1], [-7.5, 20, 0.05, 2], [1, 17, 0.12, 3], [9.5, 18.5, -0.15, 0], [18, 17.5, 0.1, 1], [26, 20, -0.1, 2], [-20, 29, 0.1, 2], [-10.5, 30, -0.1, 3], [-1, 28, 0.0, 1], [9, 29.5, 0.15, 2], [19, 29, -0.05, 0]]
	for i in places.size():
		var p: Array = places[i]
		clay.frame = facing(VILLAGE, p[0], p[1], p[2])
		props.house(clay, p[3], walls[i % walls.size()], doors[i % doors.size()], i)
	for spot in [[-12, 12.5], [5, 12.5], [22, 13]]:
		clay.frame = facing(VILLAGE, spot[0], spot[1], 0.3)
		props.fish_rack(clay)
	add("Village", clay.mesh(), dressed)
	clay = Clay.new()
	# The pier ends exactly where boats stop.
	var end := polar(deg_to_rad(VILLAGE - 3.0), bay.radius + 0.5)
	clay.frame = Transform3D(Basis(Vector3.UP, atan2(end.x, end.z)), end)
	props.pier(clay)
	var beached := [[VILLAGE, 13.0, 5.5, 0.5, Color("4f9aa5")], [VILLAGE, 19.0, 6.5, -0.35, Color("d8b04a")], [VILLAGE, -14.0, 5.5, 0.9, Color("c9623f")], [95.0, 0.0, 6.0, 2.6, Color("e4dccb")], [20.0, 0.0, 5.5, 1.1, Color("5b7f9c")]]
	for place: Array in beached:
		clay.frame = facing(place[0], place[1], place[2], place[3])
		clay.frame.basis = clay.frame.basis * Basis(Vector3.BACK, 0.16)
		clay.frame.origin.y += 0.28
		props.skiff(clay, place[4])
	add("Waterfront", clay.mesh(), dressed)
	clay = Clay.new()
	var bed_at := polar(deg_to_rad(OPEN_SEA - 13.0), bay.radius + 32.0)
	clay.frame = Transform3D(Basis(Vector3.UP, atan2(bed_at.x, bed_at.z) + PI * 0.5 - 0.35) * Basis(Vector3.BACK, 0.13) * Basis(Vector3.RIGHT, 0.045), bed_at - Vector3.UP * 1.2)
	props.freighter(clay)
	add("Freighter", clay.mesh(), dressed)
	clay = Clay.new()
	clay.frame = Transform3D(Basis.IDENTITY, standing(OPEN_SEA + 52.0, 0, 22.0) - Vector3.UP * 0.5)
	props.lighthouse(clay)
	add("Lighthouse", clay.mesh(), dressed)

func plants(props: Props) -> void:
	var assets := Assets.new()
	var olive := flat(Color("55602c"))
	var dry := flat(Color("8c7a3a"))
	var straw := flat(Color("b79a4c"))
	# Broken beds stand out of the cliffs, with loose blocks at their foot.
	for i in 150:
		var degrees := rng.randf() * 360.0
		var turn := deg_to_rad(degrees)
		if sector(turn, OPEN_SEA, 38.0, 6.0) > 0.0 or sector(turn, VILLAGE, 27.0, 4.0) > 0.0:
			continue
		var inland := rng.randf_range(14.5, 27.0)
		var size := rng.randf_range(3.5, 7.5) if i % 3 else rng.randf_range(1.0, 2.2)
		if i % 3 == 0:
			inland = rng.randf_range(11.5, 15.0)
		var at := standing(degrees, 0, inland)
		at.y = minf(at.y, ground(turn, inland - size * 0.5) + size * 0.25) - size * 0.3
		assets.scatter("Rock_Medium_%d" % (1 + i % 3), at, Vector3(size * 1.35, size * rng.randf_range(0.9, 1.35), size * 1.1), rng.randf() * TAU, stone)
	# Scrub on the sea rocks. Low, so it does not look like cover.
	for i in bay.rocks.size():
		var rock: Dictionary = bay.rocks[i]
		for k in (4 if rock.radius > 4.0 else 2):
			var spot: Vector3 = rock.at + polar(i * 1.7 + k * 1.9, rock.radius * rng.randf_range(0.2, 0.55)) + Vector3.UP * rock.height * 0.9
			var wide: float = rng.randf_range(0.5, 0.9) * (1.0 + rock.radius * 0.22)
			assets.scatter("Bush_Common" if k % 2 == 0 else "Grass_Wispy_Tall", spot, Vector3(1.3, 0.75, 1.0) * wide, rng.randf() * TAU, (olive if i % 2 else dry) if k % 2 == 0 else straw)
	# Stones on the sand bar and at the mouth.
	for i in 26:
		var degrees := OPEN_SEA + rng.randf_range(-44.0, 44.0)
		var size := rng.randf_range(0.5, 1.5)
		var at := standing(degrees, 0, rng.randf_range(4.0, 11.0))
		assets.scatter("Rock_Medium_%d" % (1 + i % 3), at - Vector3.UP * size * 0.25, Vector3(size * 1.5, size * 0.8, size), rng.randf() * TAU, stone)
	for i in 54:
		var degrees := rng.randf() * 360.0
		var turn := deg_to_rad(degrees)
		if sector(turn, OPEN_SEA, 42.0, 4.0) > 0.0:
			continue
		var inland := rng.randf_range(24.0, 62.0)
		if sector(turn, VILLAGE, 27.0, 4.0) > 0.0:
			inland = rng.randf_range(37.0, 62.0)
		var at := standing(degrees, 0, inland)
		if absf(ground(turn, inland + 1.0) - at.y) > 0.9:
			continue
		var size := rng.randf_range(6.0, 10.0)
		assets.scatter("TwistedTree_1" if i % 2 else "TwistedTree_3", at - Vector3.UP * 0.3, Vector3(size * 1.26, size * 0.9, size), rng.randf() * TAU)
	for i in 300:
		var degrees := rng.randf() * 360.0
		var turn := deg_to_rad(degrees)
		var open := sector(turn, OPEN_SEA, 38.0, 6.0) > 0.0
		var inland := rng.randf_range(5.0, 9.0) if open else rng.randf_range(8.5, 60.0)
		if sector(turn, VILLAGE, 24.0, 4.0) > 0.0 and inland < 36.0:
			continue
		var at := standing(degrees, 0, inland)
		if absf(ground(turn, inland + 0.7) - at.y) > 0.6:
			continue
		if open and i % 3:
			continue
		var bush := i % 3 == 0 and not open and inland > 12.0
		var size := rng.randf_range(1.8, 3.6) if bush else rng.randf_range(0.8, 1.5)
		assets.scatter("Bush_Common" if bush else "Grass_Wispy_Tall", at - Vector3.UP * 0.1, Vector3(1.25, 0.8, 1.0) * size, rng.randf() * TAU, (olive if i % 2 else dry) if bush else straw)
	assets.save_to(root_node)
	for node in root_node.find_children("*", "MultiMeshInstance3D", true, false):
		calm(node)
	# Palms lean towards the water around the village and the long beach.
	var palms := [[], []]
	var spots := [[VILLAGE, -33, 14.5], [VILLAGE, -29, 17], [VILLAGE, -11.5, 15], [VILLAGE, 5.5, 14.5], [VILLAGE, 31, 15], [VILLAGE, 35, 18], [VILLAGE, 23, 25], [VILLAGE, -5, 25]]
	for degrees in [60.0, 68.0, 101.0, 106.0, 112.0, 20.0, 27.0, 330.0, 337.0]:
		spots.append([degrees, 0, 13.5])
		spots.append([degrees, 3.0, 12.8])
	for i in spots.size():
		var place := facing(spots[i][0], spots[i][1], spots[i][2], rng.randf_range(-0.9, 0.9))
		place.basis = place.basis.scaled(Vector3.ONE * rng.randf_range(0.85, 1.2))
		place.origin.y -= 0.2
		palms[i % 2].append(place)
	for i in 2:
		instances("Palms%d" % i, keep(props.palm(i), "palm_%d.res" % i), dressed, palms[i])

func flat(color: Color) -> StandardMaterial3D:
	var made := StandardMaterial3D.new()
	made.albedo_color = color
	made.roughness = 0.95
	return made

## The shared leaves sway. Here they stand still.
func calm(node: MultiMeshInstance3D) -> void:
	var mesh := node.multimesh.mesh
	for i in mesh.get_surface_count():
		var found := mesh.surface_get_material(i)
		if found is ShaderMaterial and found.shader.resource_path.ends_with("gum_leaves.gdshader"):
			mesh.surface_set_material(i, leaves)

func bed() -> ImageTexture:
	var image := Image.create(BED_PIXELS, BED_PIXELS, false, Image.FORMAT_RG8)
	for y in BED_PIXELS:
		for x in BED_PIXELS:
			var at := (Vector2(x + 0.5, y + 0.5) / BED_PIXELS - Vector2(0.5, 0.5)) * BED_SIZE
			var inland := at.length() - bay.radius
			var close := 8.0
			var depth: float
			if inland < 0.0:
				for rock in bay.rocks:
					close = minf(close, at.distance_to(Vector2(rock.at.x, rock.at.z)) - rock.radius)
				depth = 6.8 * (1.0 - exp(inland * 0.075))
				depth -= 3.0 * smoothstep(0.12, 0.5, relief.get_noise_2d(at.x * 1.3 + 90.0, at.y * 1.3)) * smoothstep(8.0, 20.0, -inland)
				depth = minf(depth, lerpf(1.5, 7.0, smoothstep(-0.5, 6.5, close)))
			else:
				depth = -ground(at.angle(), inland)
			image.set_pixel(x, y, Color(clampf(depth / 8.0, 0.0, 1.0), clampf(close / 8.0, 0.0, 1.0), 0))
	return ImageTexture.create_from_image(image)
