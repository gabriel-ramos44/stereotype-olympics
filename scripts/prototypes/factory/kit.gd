extends RefCounted
## Simple shapes shared by the factory prototype. Five parts told apart by shape and colour.
const COLORS: Array[Color] = [Color("ef5b4c"), Color("3f8ff0"), Color("ffc531"), Color("3fbf6f"), Color("a96be8")]
const KINDS := 5
const BOX := 0.5
const CARDBOARD := Color("c99a62")
## Boxes without an owner.
const SPARE := Color("f4f1ea")
static var _meshes: Array[Mesh] = []
static var _paints: Dictionary[Color, StandardMaterial3D] = {}
static var _box: BoxMesh

static func paint(color: Color) -> StandardMaterial3D:
	if not _paints.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.85
		_paints[color] = material
	return _paints[color]

## Ball, cube, prism, ring and cross.
static func part_mesh(kind: int) -> Mesh:
	if _meshes.is_empty():
		var ball := SphereMesh.new()
		ball.radius = 0.23
		ball.height = 0.46
		var cube := BoxMesh.new()
		cube.size = Vector3.ONE * 0.38
		var prism := PrismMesh.new()
		prism.size = Vector3(0.52, 0.48, 0.3)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.12
		ring.outer_radius = 0.27
		_meshes.assign([ball, cube, prism, ring, cross()])
	return _meshes[kind]

static func cross() -> ArrayMesh:
	var surface := SurfaceTool.new()
	for size: Vector3 in [Vector3(0.54, 0.2, 0.18), Vector3(0.18, 0.2, 0.54)]:
		var bar := BoxMesh.new()
		bar.size = size
		surface.append_from(bar, 0, Transform3D.IDENTITY)
	return surface.commit()

static func part(kind: int) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = part_mesh(kind)
	item.material_override = paint(COLORS[kind])
	return item

static func box(color := CARDBOARD) -> MeshInstance3D:
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3(BOX, BOX * 0.86, BOX)
	var item := MeshInstance3D.new()
	item.mesh = _box
	item.material_override = paint(color)
	return item

static func block(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = at
	item.material_override = paint(color)
	parent.add_child(item)
	return item

static func wall(body: StaticBody3D, size: Vector3, at: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	body.add_child(shape)
	return shape
