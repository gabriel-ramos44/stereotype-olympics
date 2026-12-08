extends RefCounted

# Shared silhouette for thrown projectiles and larger world pickups.
static func create(material: StandardMaterial3D) -> Node3D:
	var visual := Node3D.new()
	for i in range(4):
		var coil := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.20 - i * 0.043
		mesh.height = mesh.radius * 2.0
		mesh.radial_segments = 12
		mesh.rings = 6
		coil.mesh = mesh
		coil.scale = Vector3(1, 0.52, 0.85)
		coil.position = Vector3(0.009 * i * i, -0.10 + i * 0.078, 0)
		coil.material_override = material
		visual.add_child(coil)
	return visual
