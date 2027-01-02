extends Node3D
## Everything around the island: light, water, shore and what the beach-goers left there. Nothing here has collision.
## The shore keeps to the corners of the screen, so one composition serves every number of players.
const MODELS := "res://assets/environment/frozen_lake/"
const SOLID = preload("res://scripts/prototypes/lake/lake_solid.gdshader")
const DISPLAY = preload("res://scripts/ui/sports_theme.gd").DISPLAY
const TILT := deg_to_rad(52.0)
const WATER := -0.38
## Area of the baked shore maps.
const SPAN := Vector2(36, 28)
const STRETCH := 1.55
## Open water between the widest island and the shore.
const CHANNEL := 1.85
## The offsets below were arranged for this half width.
const BASE_WIDTH := 10.99
## Piece, offset from the corner towards the middle, and turn in degrees.
const CORNERS := {
	Vector2(-1, -1): [["pine", 0.5, 4.6, 0], ["pine", 1.0, 1.3, 40], ["pine_small", 1.75, 3.5, 10], ["hut", 3.25, 1.35, 9], ["logs", 5.5, 0.75, 4], ["pine_small", 6.9, 0.1, 70], ["pine", -0.3, 2.9, 200], ["sled", 1.15, 2.75, -62], ["rock", 0.3, 5.5, 30]],
	Vector2(1, -1): [["car", 2.95, 1.4, -22], ["pine", 1.4, 0.1, 20], ["pine_small", 0.0, 4.6, 130], ["pine", 5.3, -0.3, 60], ["pine_small", 6.1, 0.2, 0], ["fishing", 0.95, 3.0, 215], ["rock", 7.0, 0.15, 80]],
	Vector2(-1, 1): [["parasol", 1.35, 1.35, 0], ["lounger", 0.75, 1.5, 24], ["lounger_teal", 2.35, 1.15, 14], ["cooler", 1.55, 0.35, -8], ["towel", 3.75, 0.95, -16], ["sandals", 4.65, 0.55, 20], ["castle", 0.95, 3.2, 10], ["ball", 2.35, 2.35, 0], ["rock_flat", 6.0, 0.25, 0], ["pine_small", -0.1, 3.9, 0], ["radio", 3.0, 0.35, 12]],
	Vector2(1, 1): [["grill", 2.45, 1.75, 8], ["parasol_teal", 0.95, 0.95, 0], ["towel_sun", 1.3, 2.35, 24], ["boots", 2.25, 2.55, -14], ["fishing", 4.35, 0.75, 175], ["ring", 0.55, 3.15, 0], ["sign", 3.05, 0.7, -8], ["rock", 0.15, 4.5, 50], ["cooler", 1.35, 1.45, -20], ["rock_flat", 6.4, 0.2, 40]],
}
## Smooth ice where the car and the rods stand: corner, offset, radii.
const SHELVES := [[Vector2(1, -1), Vector2(1.9, 2.4), Vector2(3.4, 2.2)], [Vector2(1, 1), Vector2(4.5, 0.6), Vector2(1.9, 1.1)]]
static var _models: Dictionary[String, Mesh] = {}
static var _materials: Dictionary[float, ShaderMaterial] = {}
var previous_msaa: Viewport.MSAA
var land := Node3D.new()
var shore := ShaderMaterial.new()
var water := ShaderMaterial.new()

func _enter_tree() -> void:
	previous_msaa = get_viewport().msaa_3d
	if previous_msaa == Viewport.MSAA_DISABLED:
		get_viewport().msaa_3d = Viewport.MSAA_2X

func _exit_tree() -> void:
	get_viewport().msaa_3d = previous_msaa

static func model(key: String) -> Mesh:
	if not _models.has(key):
		_models[key] = load(MODELS + key + ".res")
	return _models[key]

static func noise() -> Texture2D:
	return load(MODELS + "noise.res")

## Painted models. Scenery is quieter than what matters for the match.
static func solid(quiet := 0.0) -> ShaderMaterial:
	if not _materials.has(quiet):
		var material := ShaderMaterial.new()
		material.shader = SOLID
		material.set_shader_parameter("quiet", quiet)
		_materials[quiet] = material
	return _materials[quiet]

## Half the width and half the depth of the floor that the camera shows.
static func view(radius: float) -> Vector2:
	var size := 2.0 * radius * sin(TILT) + 2.6
	return Vector2(size * 8.0 / 9.0, size * 0.5 / sin(TILT))

## Metres inland from the waterline. Negative over the lake.
static func inland(at: Vector2, radius: float) -> float:
	var turn := at.angle()
	var size := Vector2(radius * STRETCH, radius) + Vector2.ONE * (CHANNEL + 0.16 * sin(turn * 9.0 + 1.0) + 0.1 * sin(turn * 17.0))
	var even := (at / size).length()
	if even < 0.01:
		return -radius
	return (even - 1.0) * even / (at / (size * size)).length()

static func shelf(at: Vector2, radius: float) -> float:
	var half := view(radius)
	var most := 0.0
	for spot: Array in SHELVES:
		var middle: Vector2 = spot[0] * (half - spot[1] * half.x / BASE_WIDTH)
		var size: Vector2 = spot[2] * half.x / BASE_WIDTH
		var away := (at - middle) / size
		most = maxf(most, 1.0 - smoothstep(0.75, 1.0, away.length() + 0.06 * sin(away.angle() * 5.0)))
	return most

static func height(at: Vector2, radius: float) -> float:
	var away := inland(at, radius)
	var bank := WATER - 0.5 + 0.5 * smoothstep(-1.3, 0.0, away) + 0.34 * smoothstep(0.0, 1.5, away)
	var waves := 0.1 * smoothstep(0.8, 2.4, away) * (sin(at.x * 1.1 + 0.6) * sin(at.y * 1.4) + 0.5 * sin(at.x * 2.3 + at.y * 1.7))
	return lerpf(bank + waves, WATER + 0.16, shelf(at, radius) * smoothstep(-0.1, 0.1, away))

## Poses of every piece. The builder reads it to bake the shade on the shore.
static func plan(radius: float) -> Dictionary:
	var poses := {}
	var half := view(radius)
	var spread := half.x / BASE_WIDTH
	for side: Vector2 in CORNERS:
		for item: Array in CORNERS[side]:
			put(poses, item[0], side * (half - Vector2(item[1], item[2]) * spread), radius, item[3])
	# Dry reeds and low snow along the waterline.
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 120:
		var turn := TAU * (i + rng.randf()) / 120.0
		var inside := rng.randf_range(0.1, 0.75)
		var at := Vector2.from_angle(turn) * half * 0.8
		while inland(at, radius) < inside:
			at *= 1.01
		if absf(at.x) > half.x + 0.6 or absf(at.y) > half.y + 0.6 or shelf(at, radius) > 0.1:
			continue
		if i % 3 == 0:
			put(poses, "reeds", at, radius, rng.randf() * 360.0, rng.randf_range(0.7, 1.0))
		elif i % 7 == 0:
			put(poses, "rock_flat", at, radius, rng.randf() * 360.0, rng.randf_range(0.45, 0.8))
	return poses

static func put(poses: Dictionary, key: String, at: Vector2, radius: float, degrees: float, size := 1.0) -> void:
	if not poses.has(key):
		poses[key] = []
	poses[key].append(Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)).scaled(Vector3.ONE * size), Vector3(at.x, height(at, radius), at.y)))

func _init() -> void:
	light()
	add_child(land)
	shore.shader = preload("res://scripts/prototypes/lake/lake_shore.gdshader")
	water.shader = preload("res://scripts/prototypes/lake/lake_water.gdshader")
	for material: ShaderMaterial in [shore, water]:
		material.set_shader_parameter("noise_map", noise())
		material.set_shader_parameter("span", SPAN)
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 46)
	var surface := MeshInstance3D.new()
	surface.mesh = plane
	surface.position.y = WATER
	surface.material_override = water
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)

func build(count: int, radius: float) -> void:
	for old in land.get_children():
		land.remove_child(old)
		old.queue_free()
	for material: ShaderMaterial in [shore, water]:
		material.set_shader_parameter("ground_map", load(MODELS + "ground_%d.res" % count))
	var ground := MeshInstance3D.new()
	ground.mesh = model("shore_%d" % count)
	ground.material_override = shore
	land.add_child(ground)
	var poses := plan(radius)
	for key: String in poses:
		scatter(key, poses[key])
	var board: Transform3D = poses["sign"][0]
	var label := Label3D.new()
	label.text = tr("BEACH")
	label.font = DISPLAY
	label.font_size = 48
	label.pixel_size = 0.4 / 48.0
	label.outline_size = 0
	label.modulate = Color("eee3cd")
	label.transform = board * Transform3D(Basis.IDENTITY, Vector3(0, 0.85, 0.062))
	land.add_child(label)

func scatter(key: String, poses: Array) -> void:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = model(key)
	group.instance_count = poses.size()
	for i in poses.size():
		group.set_instance_transform(i, poses[i])
	var batch := MultiMeshInstance3D.new()
	batch.name = key
	batch.multimesh = group
	batch.material_override = solid(0.28)
	land.add_child(batch)

func light() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("3c8fa8")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("bcd6ff")
	environment.ambient_light_energy = 0.40
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_color = Color("ffe9c2")
	sun.light_energy = 1.12
	sun.light_specular = 0.4
	sun.shadow_enabled = true
	sun.shadow_blur = 0.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)
