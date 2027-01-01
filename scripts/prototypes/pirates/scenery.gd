extends Node3D
## Everything seen around the boats: light, sky, sea and the finished map of each number of players.
## Maps come from tools/build_pirate_bay.gd and follow the circles of bay.gd. Decides nothing.
const Bay = preload("res://scripts/prototypes/pirates/bay.gd")
const ART := "res://assets/environment/pirate_bay/"
const SUN := Vector3(-38, -52, 0)
static var prop: ShaderMaterial
var water := ShaderMaterial.new()
## Foam patches ride the same waves as the sea.
var foam := ShaderMaterial.new()
var land: Node3D

func _init() -> void:
	var noise_map := preload("res://assets/environment/pirate_bay/noise.res")
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = SUN
	sun.light_color = Color("ffdcae")
	sun.light_energy = 0.95
	sun.light_specular = 0.4
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.shadow_opacity = 0.9
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_blend_splits = true
	add_child(sun)
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://scenes/minigames/kangaroo/maps/coast/sky.gdshader")
	sky.set_shader_parameter("clouds", preload("res://assets/kangaroo/outback_clouds.res"))
	sky.set_shader_parameter("sun_direction", sun.basis.z)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("b8cced")
	environment.ambient_light_energy = 0.46
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_density = 0.0016
	environment.fog_light_color = Color("a9cbe6")
	environment.fog_sky_affect = 0.0
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	water.shader = preload("res://scripts/prototypes/pirates/sea.gdshader")
	water.set_shader_parameter("noise_map", noise_map)
	water.set_shader_parameter("sun_direction", sun.basis.z)
	foam.shader = preload("res://scripts/prototypes/pirates/foam.gdshader")
	foam.set_shader_parameter("noise_map", noise_map)
	var surface := MeshInstance3D.new()
	surface.mesh = sea_mesh()
	surface.material_override = water
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)

## Shared by chests, gold and the crown.
static func prop_material() -> ShaderMaterial:
	if prop == null:
		prop = painted(Color.WHITE)
	return prop

static func painted(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/prototypes/pirates/prop.gdshader")
	material.set_shader_parameter("noise_map", preload("res://assets/environment/pirate_bay/noise.res"))
	material.set_shader_parameter("paint", color)
	return material

## Finer near the centre, where boats ride the waves, and still reaching the horizon.
func sea_mesh() -> ArrayMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	plane.subdivide_width = 170
	plane.subdivide_depth = 170
	var arrays := plane.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in points.size():
		points[i] = Vector3(signf(points[i].x) * points[i].x * points[i].x, 0, signf(points[i].z) * points[i].z * points[i].z) * 700.0
	arrays[Mesh.ARRAY_VERTEX] = points
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func build(bay: Bay) -> void:
	if land:
		remove_child(land)
		land.queue_free()
	land = load(ART + "bay_%d.scn" % bay.count).instantiate()
	add_child(land)
	water.set_shader_parameter("bed", land.get_meta("bed"))
	for material: ShaderMaterial in [water, foam]:
		material.set_shader_parameter("radius", bay.radius)

func set_clock(clock: float) -> void:
	water.set_shader_parameter("clock", clock)
	foam.set_shader_parameter("clock", clock)

static func paint(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material
