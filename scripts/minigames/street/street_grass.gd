extends Node3D
## Low planted medians with a short paved passage on the crossing axis.
const Route = preload("res://scripts/minigames/street/street_route.gd")
const BED_SIZE := Vector2(36.3, 1.76)
var section_count := 2
static var plane: PlaneMesh
static var blade: QuadMesh
static var grass: ShaderMaterial
static var ground: ShaderMaterial

func _ready() -> void:
	name = "PlantedMedians"
	if blade == null:
		blade = QuadMesh.new()
		plane = PlaneMesh.new()
		plane.size = BED_SIZE
		blade.size = Vector2(0.28, 0.24)
		blade.center_offset = Vector3(0, 0.12, 0)
		blade.subdivide_width = 2
		blade.subdivide_depth = 2
		grass = preload("res://assets/BinbunGrass/src/materials/grass_01/grass_01.tres").duplicate()
		grass.set_shader_parameter("billboard", true)
		grass.set_shader_parameter("use_instance_height", true)
		grass.set_shader_parameter("alpha_mode", 2)
		grass.set_shader_parameter("wind_velocity", Vector2(0.35, 0.15))
		grass.set_shader_parameter("color_gradient", palette([Color("738f58"), Color("64804e"), Color("567146")]))
		ground = preload("res://assets/BinbunGrass/src/materials/grass_01/grass_ground_01.tres").duplicate()
		ground.set_shader_parameter("color_gradient", palette([Color("6e8955"), Color("617b4b"), Color("536b43")]))
	for section in section_count:
		for side in [-1, 1]:
			patch(Vector3(side * 19.75, 0.041, -2.0 - section * Route.SECTION_LENGTH), 100 + section * 2 + int(side > 0))

static func palette(colors: Array[Color]) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0, 0.5, 1])
	var values := PackedColorArray()
	for color in colors:
		values.append(color)
	gradient.colors = values
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.height = 1
	return texture

func patch(at: Vector3, seed_value: int) -> void:
	var bed := Node3D.new()
	bed.position = at
	add_child(bed)
	var soil := MeshInstance3D.new()
	soil.mesh = plane
	soil.material_override = ground
	soil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bed.add_child(soil)
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = blade
	multi.instance_count = 450
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var inset := BED_SIZE * 0.5 - Vector2(0.14, 0.14)
	var planted := 0
	while planted < multi.instance_count:
		# Measure from the paved opening outward. Keep the first metre sparsely planted.
		var along := rng.randf_range(0.25, 2.0 * inset.x - 0.50)
		var center_x := signf(at.x) * (along - inset.x)
		var center_z := rng.randf_range(-inset.y + 0.18, inset.y - 0.18)
		var group_size := 2 if along < 1.5 else rng.randi_range(5, 10)
		# Broad patches of taller blades alternate with short turf along the median.
		var growth := smoothstep(0.25, 0.85, sin(along * 0.87 + seed_value * 1.7))
		var height_scale := 1.0 + 1.5 * growth * smoothstep(1.8, 3.0, along)
		var basis := Basis.from_scale(Vector3(1.0, height_scale, 1.0))
		for i in mini(group_size, multi.instance_count - planted):
			var position := Vector3(clampf(center_x + rng.randf_range(-0.47, 0.47), -inset.x, inset.x), 0, center_z + rng.randf_range(-0.18, 0.18))
			multi.set_instance_transform(planted, Transform3D(basis, position))
			planted += 1
	var blades := MultiMeshInstance3D.new()
	blades.multimesh = multi
	blades.material_override = grass
	blades.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blades.extra_cull_margin = 0.2
	bed.add_child(blades)
