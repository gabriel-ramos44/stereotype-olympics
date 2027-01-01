extends Node3D
## Blockout of the bay: the sea, round rocks for cover and the shore. Gameplay happens on the plane y = 0.
const RADIUS := 66.0
## Centre on the sea, radius and height.
const ROCKS: Array[Dictionary] = [
	{"at": Vector3(24.2, 0, -14.0), "radius": 5.0, "height": 7.0},
	{"at": Vector3(0, 0, -33.0), "radius": 4.0, "height": 6.0},
	{"at": Vector3(-22.5, 0, -13.0), "radius": 6.0, "height": 8.0},
	{"at": Vector3(-26.8, 0, 15.5), "radius": 3.6, "height": 5.5},
	{"at": Vector3(0, 0, 28.0), "radius": 5.5, "height": 7.5},
	{"at": Vector3(28.6, 0, 16.5), "radius": 4.4, "height": 6.5},
	{"at": Vector3(0, 0, -54.0), "radius": 3.4, "height": 5.0},
	{"at": Vector3(-46.8, 0, 27.0), "radius": 3.4, "height": 5.0},
	{"at": Vector3(46.8, 0, 27.0), "radius": 3.4, "height": 5.0},
	{"at": Vector3(13.5, 0, 2.0), "radius": 1.8, "height": 4.0},
	{"at": Vector3(-13.5, 0, -2.0), "radius": 1.8, "height": 4.0},
]
var water := ShaderMaterial.new()

func _init() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("3d8fd6")
	sky.sky_horizon_color = Color("bfe3f2")
	sky.ground_horizon_color = Color("bfe3f2")
	environment.sky.sky_material = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("cfe4f2")
	environment.ambient_light_energy = 0.55
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_color = Color("fff0d2")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	water.shader = preload("res://scripts/prototypes/pirates/sea.gdshader")
	var sea := PlaneMesh.new()
	sea.size = Vector2(420, 420)
	sea.subdivide_width = 150
	sea.subdivide_depth = 150
	sea.material = water
	var surface := piece(sea, Vector3.ZERO, null)
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var stone := paint(Color("b98a5e"))
	for rock in ROCKS:
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = rock.radius
		mesh.top_radius = rock.radius * 0.72
		mesh.height = rock.height + 2.0
		mesh.radial_segments = 11
		mesh.rings = 1
		piece(mesh, rock.at + Vector3.UP * (rock.height * 0.5 - 1.0), stone)
	var sand := paint(Color("e2c48d"))
	for i in 44:
		var angle := TAU * i / 44.0
		var mesh := BoxMesh.new()
		# Low enough for the camera to see over it.
		mesh.size = Vector3(12.5, 2.6 + 0.8 * sin(i * 2.3), 9.0)
		var bank := piece(mesh, Vector3(cos(angle), 0, sin(angle)) * (RADIUS + 6.5), sand)
		bank.rotation.y = PI * 0.5 - angle

static func paint(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material

func piece(mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = at
	item.material_override = material
	add_child(item)
	return item

## Same waves as sea.gdshader. They only move what is seen.
static func height(at: Vector3, clock: float) -> float:
	return 0.28 * sin(at.x * 0.21 + at.z * 0.09 + clock * 1.1) + 0.18 * sin(at.z * 0.31 - at.x * 0.12 + clock * 1.5)

static func spawn(slot: int) -> Vector3:
	var angle := TAU * slot / 6.0
	return Vector3(cos(angle), 0, sin(angle)) * 48.0

static func is_clear(at: Vector3, margin: float) -> bool:
	return Vector2(at.x, at.z).length() < RADIUS - margin and ROCKS.all(func(rock: Dictionary): return rock.at.distance_to(at) > rock.radius + margin)

## How far along the segment the first rock is, from 0 to 1. INF when the way is free.
static func rock_hit(from: Vector3, to: Vector3) -> float:
	var first := INF
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for rock in ROCKS:
		var part := Geometry2D.segment_intersects_circle(a, b, Vector2(rock.at.x, rock.at.z), rock.radius)
		if part >= 0.0 and part < first and lerpf(from.y, to.y, part) < rock.height:
			first = part
	return first
