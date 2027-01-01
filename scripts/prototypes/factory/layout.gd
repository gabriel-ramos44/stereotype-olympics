extends Node3D
## Round floor with the loading platform in the middle. Stations are spread evenly for two to six players,
## so everyone has the same distances. Fewer players get a smaller floor and meet more often.
const Kit = preload("res://scripts/prototypes/factory/kit.gd")
const RADII := {2: 7.0, 3: 7.0, 4: 7.5, 5: 8.0, 6: 8.5}
const WIDTH := 4.5
const DEPTH := 4.0
const PLATFORM := 1.6
const TILT := deg_to_rad(50.0)
var count := 0
var radius := 0.0

static func turn(slot: int, players: int) -> float:
	return TAU * slot / players

## Local +Z points outwards, so each owner sees the own station the same way.
static func station(slot: int, players: int, distance: float) -> Transform3D:
	var basis := Basis(Vector3.UP, turn(slot, players))
	return Transform3D(basis, basis.z * distance)

## The rail between stations. Nobody leaves the floor.
static func rail_at(distance: float) -> float:
	return distance - 1.65

## Height of the picture that fits the whole floor.
static func view_size(distance: float) -> float:
	return 2.0 * (distance + DEPTH * 0.5) * sin(TILT) + 2.2

func setup(players: int, distance: float, yaw: float) -> void:
	count = players
	radius = distance
	var rail_radius := rail_at(radius)
	var ground := PlaneMesh.new()
	ground.size = Vector2(90, 90)
	var slab := MeshInstance3D.new()
	slab.mesh = ground
	slab.material_override = Kit.paint(Color("6f7d8c"))
	add_child(slab)
	var disc := CylinderMesh.new()
	disc.top_radius = rail_radius
	disc.bottom_radius = rail_radius
	disc.height = 0.02
	var middle := MeshInstance3D.new()
	middle.mesh = disc
	middle.position.y = 0.005
	middle.material_override = Kit.paint(Color("93a1ad"))
	add_child(middle)
	var line := TorusMesh.new()
	line.inner_radius = PLATFORM + 0.62
	line.outer_radius = PLATFORM + 0.78
	var mark := MeshInstance3D.new()
	mark.mesh = line
	mark.scale.y = 0.1
	mark.position.y = 0.02
	mark.material_override = Kit.paint(Color("ffc531"))
	add_child(mark)
	var body := StaticBody3D.new()
	add_child(body)
	Kit.wall(body, Vector3(90, 1, 90), Vector3(0, -0.5, 0))
	var drum := CollisionShape3D.new()
	drum.shape = CylinderShape3D.new()
	drum.shape.radius = PLATFORM
	drum.shape.height = 3.0
	drum.position.y = 1.5
	body.add_child(drum)
	var corner := atan2(WIDTH * 0.5, radius - DEPTH * 0.5)
	for slot in count:
		var from := turn(slot, count) + corner
		var to := turn(slot + 1, count) - corner
		var pieces := maxi(1, ceili((to - from) / deg_to_rad(15.0)))
		for i in pieces:
			var a := lerpf(from, to, float(i) / pieces)
			var b := lerpf(from, to, float(i + 1) / pieces)
			var start := Vector3(sin(a), 0, cos(a)) * rail_radius
			var end := Vector3(sin(b), 0, cos(b)) * rail_radius
			var size := Vector3(0.16, 0.5, start.distance_to(end) + 0.1)
			var along := Basis.looking_at(end - start)
			var rail := Kit.block(self, size, (start + end) * 0.5 + Vector3.UP * 0.25, Color("ffc531") if i % 2 else Color("3a4656"))
			rail.basis = along
			var shape := Kit.wall(body, Vector3(size.x, 3.0, size.z), (start + end) * 0.5 + Vector3.UP * 1.5)
			shape.basis = along
	# Turned with the camera, so every player sees the same light and a full screen.
	var view := Node3D.new()
	view.rotation.y = yaw
	add_child(view)
	build_light(view)
	build_surroundings(view, Basis(Vector3.UP, yaw))

## Blockout of the rest of the factory. Nobody reaches it and nothing here has collision.
func build_surroundings(view: Node3D, turned: Basis) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var steel := Color("55616f")
	var dark := Color("3f4a57")
	var size := view_size(radius)
	var wide := size * 0.5 * 16.0 / 9.0 + 2.5
	var deep := size * 0.5 / sin(TILT) + 2.0
	var belt_x := radius + 4.4
	Kit.block(view, Vector3(wide * 2.0 + 8.0, 4.0, 0.5), Vector3(0, 2.0, -radius - 3.3), dark)
	for side in [-1.0, 1.0]:
		Kit.block(view, Vector3(1.5, 0.7, deep * 2.0 + 6.0), Vector3(side * belt_x, 0.35, 0), steel)
		Kit.block(view, Vector3(1.15, 0.06, deep * 2.0 + 6.0), Vector3(side * belt_x, 0.72, 0), dark)
		var z := -deep
		while z < deep:
			Kit.block(view, Vector3(0.75, 0.6, 0.75), Vector3(side * belt_x, 1.05, z), Color("a98a63"))
			z += rng.randf_range(1.5, 3.2)
	var x := -wide
	while x <= wide:
		var z := -radius - 1.9
		while z <= deep:
			var at := Vector3(x + rng.randf_range(-0.3, 0.3), 0, z + rng.randf_range(-0.3, 0.3))
			if absf(absf(at.x) - belt_x) > 1.7 and is_outside(turned * at, 1.05):
				# Low in front, where it would cover the players.
				var tall := 1.0 if at.z > 0.0 else 2.0
				match rng.randi_range(0, 4):
					0:
						Kit.block(view, Vector3(1.5, 0.12, 1.5), at + Vector3.UP * 0.06, Color("7d6549"))
						Kit.block(view, Vector3(1.25, 0.7 * tall, 1.25), at + Vector3.UP * (0.12 + 0.35 * tall), Color("a98a63"))
					1:
						Kit.block(view, Vector3(1.6, 0.8 * tall, 1.1), at + Vector3.UP * 0.4 * tall, steel)
						Kit.block(view, Vector3(0.5, 0.3, 0.5), at + Vector3(0.3, 0.8 * tall + 0.15, 0), dark)
					2:
						for i in 3:
							var can := CylinderMesh.new()
							can.top_radius = 0.34
							can.bottom_radius = 0.34
							can.height = 0.9
							var barrel := MeshInstance3D.new()
							barrel.mesh = can
							barrel.position = at + Vector3(cos(i * 2.1) * 0.42, 0.45, sin(i * 2.1) * 0.42)
							barrel.material_override = Kit.paint(Color("4f6f86"))
							view.add_child(barrel)
					3:
						Kit.block(view, Vector3(1.9, 0.02, 1.9), at + Vector3.UP * 0.01, Color("7f8c99"))
			z += 2.5
		x += 2.5

func is_outside(at: Vector3, margin: float) -> bool:
	if Vector2(at.x, at.z).length() < rail_at(radius) + margin:
		return false
	for slot in count:
		var local := station(slot, count, radius).affine_inverse() * at
		if absf(local.x) < WIDTH * 0.5 + margin and absf(local.z) < DEPTH * 0.5 + margin:
			return false
	return true

func build_light(view: Node3D) -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("3f4a57")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d5e2f0")
	environment.ambient_light_energy = 0.35
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -32, 0)
	sun.light_color = Color("fff1da")
	sun.light_energy = 0.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	view.add_child(sun)
