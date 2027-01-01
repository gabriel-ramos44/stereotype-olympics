extends Node3D
## The factory around the play area: floor, rails, scenery and light. Nothing here has collision.
## Everything turns with the camera, so each number of players needs a single composition for every seat.
const Kit = preload("res://scripts/prototypes/factory/kit.gd")
const Layout = preload("res://scripts/prototypes/factory/layout.gd")
const DISPLAY = preload("res://scripts/ui/sports_theme.gd").DISPLAY
const SPAN := Vector2(48, 36)
const CREAM := Color("e9e0cd")
const YELLOW := Color("e5b249")
## Back wall and the two side aisles, as close as the stations allow.
const WALL_Z := {2: -9.7, 3: -8.3, 4: -10.2, 5: -10.3, 6: -11.2}
const SIDE_X := {2: 8.3, 3: 10.7, 4: 11.3, 5: 11.9, 6: 11.9}
const WALL_PIECE := 4.0
## Piece, x, z and turn in degrees, for the corners that the stations leave free.
const CORNERS := {
	2: [["moulder", -5.0, -8.1, 0], ["desk", 5.2, -7.9, -4], ["stool", 4.3, -6.9, 0], ["crate_bags", -5.5, 6.9, 12], ["crate_shoes", -3.9, 8.2, -5], ["rolls", 5.3, 7.5, -8], ["cone", 3.5, 8.6, 0]],
	3: [["compressor", -1.2, -7.3, 0], ["stacker_low", 1.1, -7.0, 4], ["moulder", -6.4, 4.0, 90], ["crate_glasses", -4.3, 7.0, 10], ["stool", -7.6, 7.4, 0], ["rolls", 6.9, 3.9, 0], ["desk", 5.3, 7.3, 6], ["drums", 8.0, 6.5, 0], ["cone", 3.3, 8.6, 0], ["crate_bags", -7.6, 1.6, 0]],
	4: [["moulder", -5.7, -8.6, 0], ["crate_shoes", -7.8, -6.2, 8], ["desk", 5.5, -8.3, -4], ["drums", 8.1, -6.5, 0], ["rolls", -6.0, 7.5, 6], ["cone", -3.5, 8.9, 0], ["crate_glasses", 5.1, 7.6, -10], ["crate_bags", 7.5, 6.1, 14]],
	5: [["compressor", -0.9, -9.1, 0], ["cone", 1.2, -8.8, 0], ["drums", -9.5, -5.5, 0], ["desk", 9.2, -6.4, 0], ["stool", 8.6, -5.3, 0], ["rolls", -6.0, 7.9, 6], ["cone", -3.5, 9.4, 0], ["crate_bags", 5.3, 7.6, -8], ["crate_shoes", 7.5, 8.9, 10]],
	6: [["moulder", -8.0, -9.6, 0], ["desk", 5.0, -9.6, 0], ["drums", 8.2, -9.1, 0], ["cone", -8.9, 0.0, 0], ["grate", 9.3, 0.0, 90], ["crate_bags", -5.0, 9.1, 8], ["rolls", -8.0, 9.3, -6], ["crate_glasses", 5.0, 9.2, -8], ["trolley", 7.7, 9.5, 6]],
}
## Invented brands on the wall, with the product that each one copies.
const ADS := ["SNEEKERZ", "FONE 12½", "HANDBEG", "WATCHN'T", "SHADEZ"]
static var _scenery: ShaderMaterial
static var _paint: ShaderMaterial
var previous_msaa: Viewport.MSAA

func _enter_tree() -> void:
	previous_msaa = get_viewport().msaa_3d
	if previous_msaa == Viewport.MSAA_DISABLED:
		get_viewport().msaa_3d = Viewport.MSAA_2X

func _exit_tree() -> void:
	get_viewport().msaa_3d = previous_msaa

## Poses of every scenery piece, in the frame of the camera. The builder reads it to bake the floor shade.
static func plan(count: int) -> Dictionary:
	var poses := {}
	var wall: float = WALL_Z[count]
	var side: float = SIDE_X[count]
	for i in range(-6, 7):
		# The shipping door stands on the right; behind a far station the wall stays plain.
		var kind := "wall_window"
		if i in [2, 3]:
			kind = "roller_door"
		elif i == 0:
			kind = "roller_door" if count in [3, 5] else "wall"
		elif i in [-2, 1, 5]:
			kind = "wall"
		elif i in [-3, -5]:
			kind = "wall_pipes"
		put(poses, kind, i * WALL_PIECE, wall)
	for spot: Array in posters(count):
		put(poses, "poster_%d" % spot[0], spot[1], wall + 0.05)
	# Production line on the left, from the machine at the wall to beyond the screen.
	put(poses, "line_end", -side, wall + 1.2)
	for i in 7:
		put(poses, "line_b" if i % 3 == 1 else "line", -side, wall + 3.4 + i * 3.0, 180.0 * (i % 2))
	# Aisles of stock behind it.
	var shelves := ["rack_shoes", "rack_mixed", "rack_bags"]
	# The corner of the screen stays free for the score.
	for row in range(1, 5):
		var z := wall + 1.0 + row * 4.3
		for column in 3:
			put(poses, shelves[(row + column) % 3], -side - 3.1 - column * 3.15, z)
	put(poses, "trolley", -side - 2.6, wall + 7.4, 82)
	put(poses, "stacker_low", -side - 4.9, wall + 11.6)
	# Shipping on the right: painted bays, and a forklift in front of the door.
	put(poses, "forklift", side + 1.3, wall + 4.9, 24)
	put(poses, "stacker", side + 3.9, wall + 2.1)
	put(poses, "stacker_low", side + 6.3, wall + 2.1)
	var freight := ["stacker_low", "", "drums", "stacker", "stacker_low", ""]
	for row in 6:
		var z := wall + 8.4 + row * 2.5
		if freight[row]:
			put(poses, freight[row], side + 0.6, z, 2.0 * (row % 3 - 1))
		for column in range(1, 4):
			var far: String = ["stacker", "stacker_low", "rolls", "stacker", "", "drums"][(row + column * 2) % 6]
			if far:
				put(poses, far, side + 0.6 + column * 2.75, z, 2.0 * ((row + column) % 3 - 1))
	for x in [side - 1.0, side + 2.2]:
		put(poses, "bollard", x, wall + 0.9)
	for item: Array in CORNERS[count]:
		put(poses, item[0], item[1], item[2], item[3])
	return poses

static func put(poses: Dictionary, key: String, x: float, z: float, degrees := 0.0) -> void:
	if not poses.has(key):
		poses[key] = []
	poses[key].append(Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)), Vector3(x, 0, z)))

## Product and x of each advert. They stay clear of the far station and the door.
static func posters(count: int) -> Array:
	if count == 2:
		return [[0, -3.45], [2, 3.4], [1, 4.93], [4, -5.05]]
	if count == 5:
		return [[0, -5.0], [4, -7.05], [1, -8.75], [2, 5.0]]
	return [[0, -3.45], [2, 3.4], [3, -7.25], [1, 4.93], [4, -5.05]]

## Warm pools under the lamps: x, z, radius and strength.
static func pools(count: int) -> Array:
	var wall: float = WALL_Z[count]
	var side: float = SIDE_X[count]
	var result := [[-side - 3.1, wall + 7.4, 4.2, 0.55], [-side - 3.1, wall + 16.0, 4.2, 0.5], [side + 1.6, wall + 5.4, 4.6, 0.65], [side + 2.0, wall + 16.0, 4.6, 0.45]]
	for i in range(-6, 7):
		if i not in [2, 3] and not (i == 0 and count in [3, 5]):
			result.append([i * WALL_PIECE + 2.0, wall + 1.0, 2.6, 0.75])
	return result

func setup(count: int, radius: float, yaw: float) -> void:
	if _scenery == null:
		_scenery = ShaderMaterial.new()
		_scenery.shader = Kit.SOLID
		_scenery.set_shader_parameter("quiet", 0.55)
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://scripts/prototypes/factory/factory_paint.gdshader")
		_paint.set_shader_parameter("grain_map", Kit.GRAIN)
	rotation.y = yaw
	light()
	var ground := PlaneMesh.new()
	ground.size = Vector2(90, 90)
	var slab := MeshInstance3D.new()
	slab.mesh = ground
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var concrete := ShaderMaterial.new()
	concrete.shader = preload("res://scripts/prototypes/factory/factory_floor.gdshader")
	concrete.set_shader_parameter("grain_map", Kit.GRAIN)
	concrete.set_shader_parameter("ground_map", load(Kit.MODELS + "ground_%d.res" % count))
	concrete.set_shader_parameter("span", SPAN)
	concrete.set_shader_parameter("rail", Layout.rail_at(radius))
	concrete.set_shader_parameter("platform", Layout.PLATFORM)
	slab.material_override = concrete
	add_child(slab)
	rails(count, radius)
	var poses := plan(count)
	for key: String in poses:
		scatter(key, poses[key], _scenery)
	lanes(count)
	signs(count)

func scatter(key: String, poses: Array, material: Material) -> void:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = Kit.model(key)
	group.instance_count = poses.size()
	for i in poses.size():
		group.set_instance_transform(i, poses[i])
	var batch := MultiMeshInstance3D.new()
	batch.name = key
	batch.multimesh = group
	batch.material_override = material
	add_child(batch)

func rails(count: int, radius: float) -> void:
	var bars := []
	var posts := []
	for piece in Layout.rail_pieces(count, radius):
		var along := Basis.looking_at(piece[1] - piece[0])
		bars.append(Transform3D(along * Basis.from_scale(Vector3(1, 1, piece[0].distance_to(piece[1]))), (piece[0] + piece[1]) * 0.5))
		for end in piece:
			posts.append(Transform3D(along, end))
	scatter("rail", bars, Kit.paint(Color.WHITE))
	scatter("rail_post", posts, Kit.paint(Color.WHITE))

## Painted aisles, freight bays and arrows, all in one mesh.
func lanes(count: int) -> void:
	var wall: float = WALL_Z[count]
	var side: float = SIDE_X[count]
	var marks := SurfaceTool.new()
	marks.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-side + 1.15, side - 1.0]:
		stripe(marks, Vector2(x, wall + 0.5), Vector2(x, 18), 0.12, YELLOW)
	stripe(marks, Vector2(-side - 1.3, wall + 0.5), Vector2(-side - 1.3, 18), 0.10, CREAM)
	for row in 6:
		var z := wall + 8.4 + row * 2.5
		for column in 4:
			var x := side + 0.6 + column * 2.75
			for s in [-1.0, 1.0]:
				stripe(marks, Vector2(x + s * 1.05, z - 1.05), Vector2(x + s * 1.05, z + 1.05), 0.08, CREAM)
			stripe(marks, Vector2(x - 1.05, z - 1.05), Vector2(x + 1.05, z - 1.05), 0.08, CREAM)
	# Keep-clear hatch in front of the shipping door.
	for i in 9:
		stripe(marks, Vector2(side - 0.6 + i * 0.7, wall + 1.4), Vector2(side + 0.1 + i * 0.7, wall + 0.5), 0.16, YELLOW)
	for z: float in [wall + 5.6, wall + 12.0]:
		var tip := Vector2(-side - 1.9, z)
		triangle(marks, tip + Vector2(0, 0.5), tip + Vector2(-0.3, 0), tip + Vector2(0.3, 0), CREAM)
		stripe(marks, tip + Vector2(0, -0.8), tip, 0.18, CREAM)
	var item := MeshInstance3D.new()
	item.mesh = marks.commit()
	item.material_override = _paint
	item.position.y = 0.008
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)

func triangle(marks: SurfaceTool, a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	if (b - a).cross(c - a) < 0.0:
		var kept := b
		b = c
		c = kept
	for point in [a, b, c]:
		marks.set_color(color)
		marks.set_normal(Vector3.UP)
		marks.add_vertex(Vector3(point.x, 0, point.y))

func stripe(marks: SurfaceTool, from: Vector2, to: Vector2, width: float, color: Color) -> void:
	var side := (to - from).normalized().orthogonal() * width * 0.5
	triangle(marks, from + side, to + side, to - side, color)
	triangle(marks, from + side, to - side, from - side, color)

func signs(count: int) -> void:
	var wall: float = WALL_Z[count]
	for spot: Array in posters(count):
		words(tr(ADS[spot[0]]), Vector3(spot[1], 0.44, wall + 0.215), 0.24, Color("fff1d8"))

func words(text: String, at: Vector3, height: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.font = DISPLAY
	label.font_size = 48
	label.pixel_size = height / 48.0
	label.outline_size = 0
	label.modulate = color
	label.position = at
	add_child(label)

func light() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("3d4349")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("cfdcff")
	environment.ambient_light_energy = 0.40
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-56, -34, 0)
	sun.light_color = Color("ffdcae")
	sun.light_energy = 0.68
	sun.light_specular = 0.4
	sun.shadow_enabled = true
	sun.shadow_blur = 0.9
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 64.0
	add_child(sun)
	var bounce := DirectionalLight3D.new()
	bounce.rotation_degrees = Vector3(-18, 48, 0)
	bounce.light_color = Color("ffe6cc")
	bounce.light_energy = 0.13
	bounce.light_specular = 0.0
	add_child(bounce)
