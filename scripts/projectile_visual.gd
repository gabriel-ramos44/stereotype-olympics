extends RefCounted

static var coil_meshes: Array[SphereMesh] = []
static var combined_mesh: ArrayMesh

# Shared silhouette for thrown projectiles and larger world pickups.
static func create(material: StandardMaterial3D) -> Node3D:
	if coil_meshes.is_empty():
		for i in range(4):
			var mesh := SphereMesh.new()
			mesh.radius = 0.20 - i * 0.043
			mesh.height = mesh.radius * 2.0
			mesh.radial_segments = 12
			mesh.rings = 6
			coil_meshes.append(mesh)
	var visual := Node3D.new()
	if combined_mesh == null:
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(4):
			var transform := Transform3D(Basis.from_scale(Vector3(1, 0.52, 0.85)), Vector3(0.009 * i * i, -0.10 + i * 0.078, 0))
			builder.append_from(coil_meshes[i], 0, transform)
		combined_mesh = builder.commit()
	var coil := MeshInstance3D.new()
	coil.mesh = combined_mesh
	coil.material_override = material
	visual.add_child(coil)
	return visual
