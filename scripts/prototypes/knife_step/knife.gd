extends Node3D
var pivot: Node3D
var blade: MeshInstance3D
var excluded: Array[RID] = []
var arm_reach := 0.64
const BLADE_ROOT := Vector3(0, 0.115, 0)
const BLADE_TIP := Vector3(-0.055, 0.68, 0)
static var shared_blade: ArrayMesh

static func blade_mesh() -> ArrayMesh:
	if shared_blade != null:
		return shared_blade
	# Wider belly and clipped curved tip distinguish the machete from a sword.
	var outline := PackedVector2Array([Vector2(-0.026, BLADE_ROOT.y), Vector2(0.032, BLADE_ROOT.y), Vector2(0.065, 0.28), Vector2(0.092, 0.48), Vector2(0.085, 0.545), Vector2(0.052, 0.59), Vector2(BLADE_TIP.x, BLADE_TIP.y), Vector2(-0.042, 0.48)])
	var triangles := Geometry2D.triangulate_polygon(outline)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.0, 1.0]:
		for index in range(0, triangles.size(), 3):
			for offset in ([0, 1, 2] if side > 0 else [2, 1, 0]):
				var point := outline[triangles[index + offset]]
				surface.add_vertex(Vector3(point.x, point.y, side * 0.014))
	for index in range(outline.size()):
		var a := outline[index]
		var b := outline[(index + 1) % outline.size()]
		for point in [Vector3(a.x, a.y, -0.014), Vector3(b.x, b.y, -0.014), Vector3(b.x, b.y, 0.014), Vector3(a.x, a.y, -0.014), Vector3(b.x, b.y, 0.014), Vector3(a.x, a.y, 0.014)]:
			surface.add_vertex(point)
	surface.generate_normals()
	shared_blade = surface.commit()
	return shared_blade

static func material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.8
	return result

static func box(parent: Node3D, size: Vector3, at: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = surface
	mesh.position = at
	parent.add_child(mesh)
	return mesh

func _ready() -> void:
	pivot = Node3D.new()
	add_child(pivot)
	var steel := material(Color("c2d5d5"))
	steel.metallic = 0.45
	blade = MeshInstance3D.new()
	blade.mesh = blade_mesh()
	blade.material_override = steel
	pivot.add_child(blade)
	box(pivot, Vector3(0.046, 0.22, 0.045), Vector3.ZERO, material(Color("603d2c")))
	box(pivot, Vector3(0.065, 0.026, 0.052), Vector3(0.006, 0.112, 0), material(Color("5d6162")))

func blade_base() -> Vector3:
	return pivot.to_global(BLADE_ROOT)

func blade_tip() -> Vector3:
	return pivot.to_global(BLADE_TIP)
