extends Node3D
## Cutaway carriage, with its own materials, lighting and modular interior.

const InteriorMesh = preload("res://scripts/minigames/japan_subway/subway_interior_mesh.gd")
const ROUTE_MAP = preload("res://assets/environment/japan_subway/route_map.png")
const CONNECTION_POSTER = preload("res://assets/environment/japan_subway/connection_poster.png")
const EASTER_EGG_CHANCE := 0.12

const SLOTS := [
	Vector3(-2.18, 0.03, -0.4), Vector3(-2.18, 0.03, 1.05),
	Vector3(-2.18, 0.03, 2.5), Vector3(2.18, 0.03, 2.5),
	Vector3(2.18, 0.03, 1.05), Vector3(2.18, 0.03, -0.4),
]
const PASSENGER_POSITION := Vector3(0.0, 0.03, 1.05)
const INTERIOR_CENTER := 8.5
const INTERIOR_LENGTH := 27.0
const BOARDING_POSITIONS := [-2.35, 5.75, 13.85]
const BENCH_CENTERS := [1.2, 9.3, 17.4]
const PLAY_AREA_MIN_Z := -1.6
const PLAY_AREA_MAX_Z := 4.9
var materials: Dictionary = {}
var meshes: Dictionary = {}
var slot_markers: Array[MeshInstance3D] = []
var side_walls: Dictionary = {}
var route_map_material: StandardMaterial3D
var poster_rng := RandomNumberGenerator.new()

func material(color: String) -> StandardMaterial3D:
	if not materials.has(color):
		var result := StandardMaterial3D.new()
		result.albedo_color = Color(color)
		result.roughness = 0.72
		materials[color] = result
	return materials[color]

func box(title: String, at: Vector3, dimensions: Vector3, color: String) -> MeshInstance3D:
	var key := str(dimensions)
	if not meshes.has(key):
		var mesh := BoxMesh.new()
		mesh.size = dimensions
		meshes[key] = mesh
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = meshes[key]
	item.material_override = material(color)
	item.position = at
	add_child(item)
	return item

func _ready() -> void:
	poster_rng.randomize()
	# Continue past both camera views: no transverse front edge in the frame.
	box("Floor", Vector3(0, -0.12, INTERIOR_CENTER), Vector3(5.8, 0.24, INTERIOR_LENGTH), "879ba6")
	box("Aisle", Vector3(0, 0.008, INTERIOR_CENTER), Vector3(2.8, 0.012, INTERIOR_LENGTH - 0.2), "90a3b0")
	for side in [-1.0, 1.0]:
		build_side_wall(side)
		build_bench(side, -4.18, 1.1, 1)
		box("RearLowWall", Vector3(side * 2.85, 0.36, -4.23), Vector3(0.12, 0.72, 1.54), "ddd6c7")
		for center: float in BENCH_CENTERS:
			build_bench(side, center, 4.46, 5)
			box("CutawayWall", Vector3(side * 2.85, 0.36, center + 0.5), Vector3(0.12, 0.72, 5.9), "ddd6c7")
			box("WallStripe", Vector3(side * 2.77, 0.65, center + 0.5), Vector3(0.04, 0.085, 5.85), "65a2af")
			if not in_play_area(center):
				build_luggage_rack(side, center)
		for z: float in BOARDING_POSITIONS:
			box("BoardingThreshold", Vector3(side * 2.64, 0.022, z), Vector3(0.42, 0.035, 2.1), "b4cbd0")
			box("BoardingSafetyZone", Vector3(side * 2.24, 0.024, z), Vector3(0.72, 0.012, 2.1), "d9c982")
			for rib in range(10):
				box("SafetyFloorRib", Vector3(side * 2.24, 0.032, z - 0.94 + rib * 0.208), Vector3(0.60, 0.006, 0.018), "c1b478")
		# Keep the interactive section open in both camera views.
		for span in [Vector2(-4.1, PLAY_AREA_MIN_Z), Vector2(PLAY_AREA_MAX_Z, 22)]:
			rail("OverheadRail", Vector3(side * 1.35, 2.8, span.x), Vector3(side * 1.35, 2.8, span.y), 0.025, "d2e1e3")
		for index in range(26):
			var z := -3.5 + index
			if in_play_area(z):
				continue
			box("Strap", Vector3(side * 1.35, 2.57, z), Vector3(0.035, 0.44, 0.035), "899ba4")
			grip(Vector3(side * 1.35, 2.28, z))
	box("RearWall", Vector3(0, 1.5, -4.95), Vector3(5.8, 3, 0.12), "e7dfce")
	build_gangway()
	build_rear_details()
	for z in [-3.45, 4.65, 12.75, 20.85]:
		box("FloorJoint", Vector3(0, 0.017, z), Vector3(5.55, 0.007, 0.025), "80939e")
	for side in [-1.0, 1.0]:
		box("FloorEdge", Vector3(side * 1.83, 0.017, INTERIOR_CENTER), Vector3(0.035, 0.008, INTERIOR_LENGTH - 0.2), "e4e6d0")
	for slot in range(SLOTS.size()):
		var seat_position: Vector3 = Vector3(signf(SLOTS[slot].x) * 2.38, 0.339, SLOTS[slot].z)
		var marker := padded("Slot%d" % slot, seat_position, Vector3(0.64, 0.018, 0.86), "ad655c", 0.065)
		slot_markers.append(marker)
	var world := WorldEnvironment.new()
	world.name = "SubwayEnvironment"
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("101820")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("e2eff5")
	world.environment.ambient_light_energy = 0.25
	add_child(world)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-65, -30, 0)
	light.light_color = Color("fff4df")
	light.light_energy = 0.40
	light.shadow_enabled = true
	add_child(light)
	# Broad, soft emphasis on the interactive section without extra shadow maps.
	var gameplay_light := SpotLight3D.new()
	gameplay_light.name = "GameplayLight"
	gameplay_light.position = Vector3(0, 4.5, 1.2)
	gameplay_light.rotation_degrees.x = -90.0
	gameplay_light.light_color = Color("fff4e6")
	gameplay_light.light_energy = 0.85
	gameplay_light.spot_range = 8.0
	gameplay_light.spot_angle = 60.0
	gameplay_light.spot_attenuation = 0.85
	gameplay_light.spot_angle_attenuation = 0.8
	gameplay_light.shadow_enabled = false
	add_child(gameplay_light)

func in_play_area(z: float) -> bool:
	return z >= PLAY_AREA_MIN_Z and z <= PLAY_AREA_MAX_Z

func padded(title: String, at: Vector3, dimensions: Vector3, color: String, radius: float) -> MeshInstance3D:
	var key := "pad%s/%s" % [dimensions, radius]
	if not meshes.has(key):
		meshes[key] = InteriorMesh.padded_box(dimensions, radius)
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = meshes[key]
	item.material_override = material(color)
	item.position = at
	add_child(item)
	return item

func rail(title: String, start: Vector3, end: Vector3, radius: float, color: String) -> void:
	var length := start.distance_to(end)
	var key := "rail%s/%s" % [length, radius]
	if not meshes.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = radius
		mesh.bottom_radius = radius
		mesh.height = length
		mesh.radial_segments = 10
		meshes[key] = mesh
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = meshes[key]
	item.material_override = material(color)
	item.position = (start + end) * 0.5
	item.quaternion = Quaternion(Vector3.UP, (end - start).normalized())
	add_child(item)

func grip(at: Vector3) -> void:
	if not meshes.has("grip"):
		meshes["grip"] = InteriorMesh.triangular_grip()
	var item := MeshInstance3D.new()
	item.name = "StrapGrip"
	item.mesh = meshes["grip"]
	item.material_override = material("eef6f3")
	item.position = at
	add_child(item)

func build_bench(side: float, center: float, length: float, cushions: int) -> void:
	box("BenchBase", Vector3(side * 2.38, 0.12, center), Vector3(0.6, 0.24, length), "515960")
	box("BenchVent", Vector3(side * 2.065, 0.14, center), Vector3(0.025, 0.15, length - 0.12), "4d6974")
	for row in range(3):
		box("VentSlat", Vector3(side * 2.045, 0.095 + row * 0.045, center), Vector3(0.02, 0.012, length - 0.2), "869da4")
	var width := length / cushions
	for cushion in range(cushions):
		var z := center - length * 0.5 + width * (cushion + 0.5)
		padded("SeatCushion", Vector3(side * 2.38, 0.28, z), Vector3(0.68, 0.1, width - 0.03), "99564e", 0.07)
		var back := padded("BackCushion", Vector3(side * 2.69, 0.65, z), Vector3(0.13, 0.65, width - 0.03), "ad655c", 0.045)
		back.rotation.z = side * -0.08
	for z in [center - length * 0.5, center + length * 0.5]:
		var divider := padded("BenchEnd", Vector3(side * 2.4, 0.49, z), Vector3(0.72, 0.09, 0.64), "e7dfce", 0.14)
		divider.rotation.x = PI * 0.5
		var tip := Vector3(side * 2.18, 0.81, z)
		rail("Armrest", Vector3(side * 2.64, 0.81, z), tip, 0.025, "b4cbd0")
		for step in range(1, 5):
			var angle := step * PI / 8.0
			var next := Vector3(side * (2.18 - 0.14 * sin(angle)), 0.67 + 0.14 * cos(angle), z)
			rail("ArmrestBend", tip, next, 0.025, "b4cbd0")
			tip = next
		if in_play_area(z):
			continue
		# Molded dividers and curved supports frame each bench beside the vestibule.
		rail("DividerCurve", tip, Vector3(side * 1.97, 1.02, z), 0.025, "d2e1e3")
		rail("DividerPole", Vector3(side * 1.97, 1.02, z), Vector3(side * 1.97, 2.8, z), 0.025, "d2e1e3")
		rail("CeilingSupport", Vector3(side * 1.97, 2.8, z), Vector3(side * 1.35, 2.8, z), 0.025, "d2e1e3")

func build_luggage_rack(side: float, center: float) -> void:
	for x in [2.12, 2.32, 2.52]:
		rail("RackSlat", Vector3(side * x, 2.65, center - 2.2), Vector3(side * x, 2.65, center + 2.2), 0.013, "b4cbd0")
	for z in [center - 2.2, center, center + 2.2]:
		rail("RackBracket", Vector3(side * 2.78, 2.84, z), Vector3(side * 2.12, 2.65, z), 0.019, "d2e1e3")

func build_side_wall(side: float) -> void:
	var wall := Node3D.new()
	wall.name = "LeftUpperWall" if side < 0 else "RightUpperWall"
	add_child(wall)
	side_walls[side] = wall
	box("SidePanel", Vector3(side * 2.85, 1.86, INTERIOR_CENTER), Vector3(0.12, 2.28, INTERIOR_LENGTH), "e7dfce").reparent(wall)
	box("UpperTrim", Vector3(side * 2.75, 2.96, INTERIOR_CENTER), Vector3(0.18, 0.12, INTERIOR_LENGTH), "a7c9c6").reparent(wall)
	for z: float in BOARDING_POSITIONS:
		build_boarding_door(side, wall, z)
	for center: float in BENCH_CENTERS:
		box("WindowSill", Vector3(side * 2.75, 1.05, center), Vector3(0.10, 0.07, 4.45), "b4cbd0").reparent(wall)
		for z in [center - 1.1, center + 1.1]:
			build_side_window(side, wall, z)
		if in_play_area(center):
			continue
		# Small graphic advertisements above the glazing; no baked text.
		for offset in [-0.85, 0.85]:
			box("PosterFrame", Vector3(side * 2.70, 2.58, center + offset), Vector3(0.045, 0.36, 0.95), "eef6f3").reparent(wall)
			box("PosterGraphic", Vector3(side * 2.67, 2.6, center + offset), Vector3(0.025, 0.21, 0.78), "b6c9a8" if offset < 0 else "d5a99b").reparent(wall)
			box("PosterRule", Vector3(side * 2.65, 2.48, center + offset), Vector3(0.012, 0.025, 0.7), "869da4").reparent(wall)
	build_side_window(side, wall, -4.18, 0.86)
	if side > 0.0:
		build_route_map(wall)

func build_route_map(wall: Node3D) -> void:
	# A single readable poster beside the right-hand boarding door.
	box("RouteMapFrame", Vector3(2.72, 1.78, 4.03), Vector3(0.045, 0.85, 1.12), "869da4").reparent(wall)
	var poster := MeshInstance3D.new()
	poster.name = "RouteMapPoster"
	var quad := QuadMesh.new()
	quad.size = Vector2(1.05, 0.7875)
	poster.mesh = quad
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = ROUTE_MAP
	paper.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	paper.roughness = 0.95
	poster.material_override = paper
	route_map_material = paper
	poster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	poster.position = Vector3(2.68, 1.78, 4.03)
	poster.rotation.y = -PI * 0.5
	wall.add_child(poster)

func roll_route_poster() -> bool:
	var rare := poster_rng.randf() < EASTER_EGG_CHANCE
	route_map_material.albedo_texture = CONNECTION_POSTER if rare else ROUTE_MAP
	return rare

func build_side_window(side: float, wall: Node3D, z: float, width := 2.13) -> void:
	var layers := [
		[2.76, Vector3(width, 1.18, 0.065), "b4cbd0"],
		[2.71, Vector3(width - 0.13, 1.05, 0.03), "3c5967"],
		[2.68, Vector3(width - 0.25, 0.93, 0.025), "56818f"],
	]
	for layer in layers:
		var frame := padded("SideWindow", Vector3(side * layer[0], 1.64, z), layer[1], layer[2], 0.04)
		frame.rotation.y = PI * 0.5
		frame.reparent(wall)
	box("SideGlassHighlight", Vector3(side * 2.66, 1.91, z), Vector3(0.012, 0.035, width - 0.36), "82a7ae").reparent(wall)
	box("SideWindowCrossbar", Vector3(side * 2.64, 1.42, z), Vector3(0.035, 0.045, width - 0.2), "b4cbd0").reparent(wall)

func show_far_wall(camera_side: float) -> void:
	# Only switch when framing a view; never rebuild geometry or poll every frame.
	for side: float in side_walls:
		side_walls[side].visible = side * camera_side < 0.0

func build_boarding_door(side: float, wall: Node3D, z: float) -> void:
	var door := Node3D.new()
	door.name = "BoardingDoor"
	add_child(door)
	# Author on a flat XY plane, then turn into the longitudinal side wall.
	box("BoardingFrame", Vector3(0, 1.2, 0), Vector3(2.15, 2.4, 0.07), "869da4").reparent(door)
	for leaf in [-1.0, 1.0]:
		box("BoardingLeaf", Vector3(leaf * 0.5, 1.17, 0.05), Vector3(0.97, 2.28, 0.04), "d4e2e4").reparent(door)
		padded("BoardingSeal", Vector3(leaf * 0.5, 1.51, 0.08), Vector3(0.74, 1.37, 0.025), "3c5967", 0.09).reparent(door)
		var glass := padded("BoardingGlass", Vector3(leaf * 0.5, 1.51, 0.10), Vector3(0.64, 1.27, 0.025), "56818f", 0.08)
		glass.reparent(door)
		box("BoardingKickplate", Vector3(leaf * 0.5, 0.3, 0.08), Vector3(0.88, 0.4, 0.025), "b4cbd0").reparent(door)
		box("DoorWarningStripe", Vector3(leaf * 0.06, 1.17, 0.12), Vector3(0.03, 2.24, 0.015), "d9c982").reparent(door)
		box("RecessedDoorHandle", Vector3(leaf * 0.16, 0.72, 0.12), Vector3(0.055, 0.13, 0.015), "4d6974").reparent(door)
	box("BoardingCenterSeal", Vector3(0, 1.17, 0.09), Vector3(0.03, 2.28, 0.025), "4d6974").reparent(door)
	padded("BoardingRouteMap", Vector3(0, 2.64, 0.08), Vector3(2.1, 0.25, 0.05), "eef6f3", 0.025).reparent(door)
	box("RouteLine", Vector3(0, 2.64, 0.12), Vector3(1.8, 0.018, 0.015), "65a2af").reparent(door)
	for stop in range(7):
		padded("RouteStop", Vector3(-0.84 + stop * 0.28, 2.64, 0.14), Vector3(0.05, 0.05, 0.012), "487184", 0.016).reparent(door)
	door.position = Vector3(side * 2.76, 0, z)
	door.rotation.y = -side * PI * 0.5
	door.reparent(wall)

func build_gangway() -> void:
	box("GangwaySurround", Vector3(0, 1.23, -4.83), Vector3(1.62, 2.46, 0.14), "4d6974")
	for side in [-1.0, 1.0]:
		for rib in range(3):
			box("GangwayFold", Vector3(side * (0.65 + rib * 0.06), 1.23, -4.71 + rib * 0.02), Vector3(0.035, 2.4, 0.09), "869da4")
	box("GangwayFrame", Vector3(0, 1.19, -4.67), Vector3(1.23, 2.38, 0.08), "b4cbd0")
	box("GangwayDoor", Vector3(0, 1.17, -4.61), Vector3(1.08, 2.28, 0.04), "d4e2e4")
	padded("GangwayWindowSeal", Vector3(0, 1.63, -4.57), Vector3(0.73, 1.05, 0.03), "3c5967", 0.04)
	padded("GangwayWindow", Vector3(0, 1.63, -4.54), Vector3(0.62, 0.94, 0.025), "56818f", 0.04)
	rail("GangwayHandle", Vector3(0.43, 0.96, -4.52), Vector3(0.43, 1.22, -4.52), 0.016, "869da4")
	box("GangwayThreshold", Vector3(0, 0.022, -4.52), Vector3(1.25, 0.03, 0.24), "b4cbd0")

func build_rear_details() -> void:
	for side in [-1.0, 1.0]:
		# Layered frames, dark seals and a thin reflection give the windows depth.
		padded("WindowFrame", Vector3(side * 1.7, 1.64, -4.75), Vector3(1.44, 1.19, 0.07), "b4cbd0", 0.045)
		padded("WindowSeal", Vector3(side * 1.7, 1.64, -4.70), Vector3(1.29, 1.04, 0.03), "3c5967", 0.04)
		padded("WindowGlass", Vector3(side * 1.7, 1.64, -4.67), Vector3(1.18, 0.93, 0.025), "56818f", 0.04)
		box("GlassHighlight", Vector3(side * 1.7, 1.91, -4.65), Vector3(1.08, 0.035, 0.012), "82a7ae")
		box("WindowCrossbar", Vector3(side * 1.7, 1.42, -4.63), Vector3(1.23, 0.045, 0.04), "b4cbd0")
	box("CeilingHeader", Vector3(0, 3.02, -4.84), Vector3(5.7, 0.15, 0.32), "a7c9c6")
	for side in [-1.0, 1.0]:
		padded("LightHousing", Vector3(side * 1.7, 2.86, -4.68), Vector3(1.25, 0.10, 0.24), "869da4", 0.045)
		padded("LightDiffuser", Vector3(side * 1.7, 2.80, -4.65), Vector3(1.1, 0.04, 0.18), "fff4df", 0.035)

func mark_local(slot: int, count: int) -> void:
	for index in range(slot_markers.size()):
		slot_markers[index].visible = index < count
		slot_markers[slot].material_override = material("63d4e3")

func sector_yaw(sector: int) -> float:
	var center: Vector3 = (SLOTS[sector * 2] + SLOTS[sector * 2 + 1]) * 0.5 - PASSENGER_POSITION
	return atan2(center.x, center.z)
