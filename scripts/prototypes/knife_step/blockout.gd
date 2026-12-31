extends Node3D

const Shapes = preload("res://scripts/prototypes/knife_step/knife.gd")
const DECK := 2.8
const HALF_SIZE := Vector2(14, 13)
const BANK := 9.5
const RAMP_START := 4.5
const RAMP_LENGTH := 4.5
const BRIDGE_Z := -1.25
const BRIDGE_WIDTH := 3.5
const METAL := Color("344954")
const EDGE := Color("b78c4f")
const BRICK := Color("935448")
const WALL_TRIM := 0.20
const Art = preload("res://scripts/prototypes/knife_step/canal_art.gd")
const LAMP_OFFSET := Art.LAMP_OFFSET
const LAMP_RADIUS := 0.46
const PAVING := Color("747984")
const TIMBER := Color("965d38")
var yard := Art.new()
var routes := AStar3D.new()
var cover: Array[Rect2] = []
var materials := {}

func _ready() -> void:
	add_child(yard)
	materials[BRICK] = yard.quay_wall
	yard.paving.set_shader_parameter("bank", Vector3(BANK,RAMP_START,RAMP_LENGTH))
	yard.quay_wall.set_shader_parameter("bank", Vector3(DECK,RAMP_START,RAMP_LENGTH))
	materials[PAVING] = yard.paving
	materials[METAL] = yard.boards
	materials[TIMBER] = yard.cargo_wood
	var brass := Shapes.material(EDGE)
	brass.metallic = 0.55
	brass.roughness = 0.34
	materials[EDGE] = brass
	materials[Color("38636a")] = yard.shallows
	solid(Vector3(0, -0.1, 0), Vector3(HALF_SIZE.x * 2, 0.2, HALF_SIZE.y * 2), PAVING)
	var span := BANK * 2
	solid(Vector3(0, DECK - 0.12, BRIDGE_Z), Vector3(span, 0.24, BRIDGE_WIDTH), METAL)
	for side in [-1, 1]:
		solid(Vector3(0, 2.25, side * (HALF_SIZE.y + 0.15)), Vector3(HALF_SIZE.x * 2 + 0.6, 4.5, 0.3), BRICK)
		solid(Vector3(side * (HALF_SIZE.x + 0.15), 2.25, 0), Vector3(0.3, 4.5, HALF_SIZE.y * 2), BRICK)
		wall_fittings(side)
		var x: float = side * (HALF_SIZE.x + BANK) / 2
		solid(Vector3(x, DECK / 2, 0), Vector3(HALF_SIZE.x - BANK, DECK, RAMP_START * 2), PAVING)
		for end in [-1, 1]:
			ramp(x, end)
		mark(Vector3(0, DECK + 0.005, BRIDGE_Z + side * (BRIDGE_WIDTH / 2 - 0.08)), Vector3(span, 0.01, 0.11), EDGE)
		for end in [-1, 1]:
			var edge_z: float = BRIDGE_Z + end * BRIDGE_WIDTH / 2
			var ramp_z: float = end * RAMP_START
			mark(Vector3(side * (BANK + 0.1), DECK + 0.005, (edge_z + ramp_z) / 2), Vector3(0.12, 0.01, absf(ramp_z - edge_z)), EDGE)
		# The continuous floor collider now supports the iron grating.
		mark(Vector3(0, -0.324, side * (HALF_SIZE.y + 1.95) / 2), Vector3(2.7, 0.008, HALF_SIZE.y - 1.95), Color("38636a"))
		# Rotate the cover layout 180 degrees between the two ends.
		crate(-side * 3.5, side * 7, 2.5, 1.5, 0.92)
		crate(side * 6, side * 6, 2.5, 1.75, 2.15)
		crate(-side * 5.5, side * 1.5, 2, 2.5, 1.9)
	yard.build(DECK, BRIDGE_Z, BRIDGE_WIDTH, BANK, HALF_SIZE)
	for slab in slabs:
		preload("res://scripts/prototypes/knife_step/quay_grade.gd").shape(slab, yard.cargo_footprints, BANK, RAMP_START+RAMP_LENGTH)
	slabs.clear()
	build_routes()

func mark(at: Vector3, size: Vector3, color: Color) -> void:
	if not materials.has(color):
		materials[color] = Shapes.material(color)
	Shapes.box(self, size, at, materials[color])

var slabs: Array[MeshInstance3D] = []

func wall_fittings(side: int) -> void:
	var fittings := StaticBody3D.new()
	add_child(fittings)
	var drain := CollisionShape3D.new()
	var arch := BoxShape3D.new()
	arch.size = Vector3(3.30, 2.65, 0.28)
	drain.shape = arch
	drain.position = Vector3(0, 1.325, side*(HALF_SIZE.y-0.14))
	fittings.add_child(drain)
	# Rounded guards slide past the projecting lanterns without catching a dash.
	var lamp := CylinderShape3D.new()
	lamp.radius = LAMP_RADIUS
	lamp.height = 2.44
	for along in [-Art.PIER_SPACING, Art.PIER_SPACING]:
		for at in [Vector3(along,3.32,side*(HALF_SIZE.y-LAMP_OFFSET)),
				Vector3(side*(HALF_SIZE.x-LAMP_OFFSET),3.32,along)]:
			var guard := CollisionShape3D.new()
			guard.shape = lamp
			guard.position = at
			fittings.add_child(guard)

func solid(at: Vector3, size: Vector3, color: Color, pitch := 0.0) -> void:
	var body := StaticBody3D.new()
	body.position = at
	body.rotation.x = pitch
	add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	if color == BRICK:
		# Cover the projecting trim and ladders without moving the rendered wall.
		var inward := -at.slide(Vector3.UP).normalized()
		shape.size += inward.abs()*WALL_TRIM
		collision.position = inward*(WALL_TRIM*0.5)
	collision.shape = shape
	body.add_child(collision)
	if not materials.has(color):
		materials[color] = Shapes.material(color)
	var visual := Shapes.box(body, size, Vector3.ZERO, materials[color])
	if color == PAVING:
		slabs.append(visual)

func ramp(x: float, end: int) -> void:
	# Close off the wedge so the player cannot get caught under the ramp.
	var wall := StaticBody3D.new()
	add_child(wall)
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for edge in [BANK, HALF_SIZE.x]:
		var corner := Vector3(signf(x) * edge, 0, end * RAMP_START)
		points.append(corner)
		points.append(corner + Vector3.UP * DECK)
		points.append(corner + Vector3.BACK * end * RAMP_LENGTH)
	shape.points = points
	var collision := CollisionShape3D.new()
	collision.shape = shape
	wall.add_child(collision)
	var hull := MeshInstance3D.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Flat faces: normals blended with the sides drew a disc on the slope.
	tool.set_smooth_group(-1)
	for index in [0, 1, 2, 3, 5, 4, 0, 3, 4, 0, 4, 1, 1, 4, 5, 1, 5, 2]:
		tool.add_vertex(points[index])
	tool.generate_normals()
	hull.mesh = tool.commit()
	hull.material_override = yard.ramp_surface
	wall.add_child(hull)

func crate(x: float, z: float, width: float, depth: float, height: float) -> void:
	solid(Vector3(x, height / 2, z), Vector3(width, height, depth), TIMBER)
	yard.cargo(Vector3(x, height / 2, z), Vector3(width, height, depth))
	cover.append(Rect2(x - width / 2, z - depth / 2, width, depth).grow(0.34))

func build_routes() -> void:
	# Each grid column can hold both the underpass and the bridge.
	var columns := {}
	var grid := Vector2i(HALF_SIZE * 2)
	for row in range(1 - grid.y, grid.y):
		for col in range(1 - grid.x, grid.x):
			var cell := Vector2i(col, row)
			var point := Vector2(cell) * 0.5
			# Keep outer route nodes clear of the drain and elevated lamps.
			if absf(point.y) > HALF_SIZE.y-0.6 and absf(point.x) < 2.0:
				continue
			var lamp := Vector2(HALF_SIZE.x-LAMP_OFFSET,Art.PIER_SPACING)
			if point.abs().distance_to(lamp) < LAMP_RADIUS+0.34:
				continue
			var heights: Array[float] = []
			if absf(point.x) > BANK:
				heights.append(DECK * clampf((RAMP_START + RAMP_LENGTH - absf(point.y)) / RAMP_LENGTH, 0, 1))
			else:
				if absf(point.x) < BANK or absf(point.y) >= RAMP_START + RAMP_LENGTH + 0.5:
					if not cover.any(func(rect): return rect.has_point(point)):
						heights.append(0.0)
				if absf(point.y - BRIDGE_Z) <= BRIDGE_WIDTH / 2 - 0.28:
					heights.append(DECK)
			columns[cell] = []
			for height in heights:
				var id := routes.get_point_count() + 1
				var at := Vector3(point.x, height, point.y)
				routes.add_point(id, at)
				columns[cell].append(id)
				for offset in [Vector2i.LEFT, Vector2i.UP]:
					for neighbor in columns.get(cell + offset, []):
						if absf(routes.get_point_position(neighbor).y - height) < 0.4:
							routes.connect_points(id, neighbor)
