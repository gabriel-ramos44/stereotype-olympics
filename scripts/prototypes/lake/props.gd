extends RefCounted
## The placeholder hat of the players and the bottle.
const Ice = preload("res://scripts/prototypes/lake/ice.gd")
const Scenery = preload("res://scripts/prototypes/lake/scenery.gd")

static func block(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = at
	item.material_override = Ice.paint(color)
	parent.add_child(item)
	return item

static func box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

static func tube(bottom: float, top: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 1
	return mesh

static func hat(color: Color) -> Node3D:
	var result := Node3D.new()
	block(result, tube(0.33, 0.29, 0.26), Vector3(0, 0.05, 0), color)
	for side in [-1, 1]:
		block(result, box(Vector3(0.09, 0.3, 0.24)), Vector3(side * 0.31, -0.13, 0), color.darkened(0.15))
	return result

## Made by tools/build_lake_art.gd. Every bottle shares the mesh and the material.
static func bottle() -> Node3D:
	var result := MeshInstance3D.new()
	result.mesh = Scenery.model("bottle")
	result.material_override = Scenery.solid()
	return result
