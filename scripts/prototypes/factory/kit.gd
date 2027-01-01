extends RefCounted
## Models and materials shared by the factory. Five fake products told apart by shape and colour.
## The meshes come from tools/build_factory_art.gd.
const COLORS: Array[Color] = [Color("f0463a"), Color("2f86f2"), Color("ffdc3c"), Color("45d47e"), Color("b46cff")]
const KINDS := 5
const BOX := 0.5
const CARDBOARD := Color("d09c60")
## Boxes without an owner.
const SPARE := Color("f4f1ea")
const MODELS := "res://assets/environment/factory/"
const SOLID = preload("res://scripts/prototypes/factory/factory_solid.gdshader")
const GRAIN = preload("res://assets/textures/street/asphalt_albedo.png")
static var _meshes: Dictionary[String, Mesh] = {}
static var _paints: Dictionary[Color, ShaderMaterial] = {}

static func model(key: String) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = load(MODELS + key + ".res")
	return _meshes[key]

## One material per colour. It tints only what each model marks as paint.
static func paint(color: Color) -> ShaderMaterial:
	if not _paints.has(color):
		var material := ShaderMaterial.new()
		material.shader = SOLID
		material.set_shader_parameter("tint", color)
		_paints[color] = material
	return _paints[color]

static func piece(key: String, color := Color.WHITE) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = model(key)
	item.material_override = paint(color)
	return item

static func part(kind: int) -> MeshInstance3D:
	return piece("part_%d" % kind)

static func box(color := CARDBOARD) -> MeshInstance3D:
	return piece("box_spare" if color == SPARE else "box", color)

static func wall(body: StaticBody3D, size: Vector3, at: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	body.add_child(shape)
	return shape
