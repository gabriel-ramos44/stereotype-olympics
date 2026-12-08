# Static background only: two baked geometry batches, no physics, scripts or shadow casting.
extends RefCounted
func build() -> Node3D:
	var skyline := Node3D.new()
	skyline.name = "CityBackdrop"
	for layer in range(2):
		var transforms: Array[Transform3D] = []
		var colors: Array[Color] = []
		var count := 22 if layer == 0 else 30
		for i in count:
			var angle := TAU * float(i) / count + (0.07 if layer == 0 else 0.13)
			var radius := (33.0 if layer == 0 else 66.0) + sin(i * 4.7) * (3.0 if layer == 0 else 7.0)
			var center := Vector3(cos(angle) * radius * 1.12, 0, sin(angle) * radius)
			var width := 4.7 + fposmod(i * 2.31, 4.0)
			var depth := 5.0 + fposmod(i * 1.73, 3.0)
			var height := (9.0 if layer == 0 else 14.0) + fposmod(i * 5.71, 7.5 if layer == 0 else 12.0)
			var tint := Color("bdab8c").lerp(Color("b18260"), fposmod(i * 0.37, 1)) if layer == 0 else Color("b5aa90").lerp(Color("a3a79b"), fposmod(i * 0.23, 1))
			var facing := Basis(Vector3.UP, -angle - PI / 2)
			add_box(transforms, colors, Transform3D(facing, center + Vector3.UP * height / 2), Vector3(width, height, depth), tint)
			# Flat cornice and recessed rooftop room give a stepped urban silhouette.
			add_box(transforms, colors, Transform3D(facing, center + Vector3.UP * (height + 0.1)), Vector3(width + 0.22, 0.25, depth + 0.22), tint.lightened(0.08))
			if i % 3 != 0:
				add_box(transforms, colors, Transform3D(facing, center + Vector3.UP * (height + 1.3)), Vector3(width * 0.55, 2.4, depth * 0.6), tint)
			if layer == 0:
				for floor_index in range(1, int(height / 2.6)):
					add_box(transforms, colors, Transform3D(facing, center + facing * Vector3(0, floor_index * 2.6 - 0.3, depth / 2 + 0.04)), Vector3(width, 0.12, 0.14), tint.lightened(0.07))
					for x in [-width * 0.28, width * 0.28]:
						var local := Vector3(x, floor_index * 2.6, depth / 2 + 0.015)
						add_box(transforms, colors, Transform3D(facing, center + facing * local), Vector3(0.85, 1.15, 0.04), Color("707d7c"))
		var batch := MeshInstance3D.new()
		batch.name = "NearbyBlocks" if layer == 0 else "DistantSilhouettes"
		var cube := BoxMesh.new()
		cube.size = Vector3.ONE
		var arrays := cube.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in transforms.size():
			var normal_basis := transforms[i].basis.inverse().transposed()
			for vertex in indices:
				builder.set_color(colors[i])
				builder.set_normal((normal_basis * normals[vertex]).normalized())
				builder.add_vertex(transforms[i] * vertices[vertex])
		builder.index()
		batch.mesh = builder.commit()
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 1.0
		if layer == 1:
			# Baked atmospheric color, avoiding fog on the playable area.
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		batch.material_override = material
		skyline.add_child(batch)
	return skyline
func add_box(transforms: Array[Transform3D], colors: Array[Color], at: Transform3D, size: Vector3, tint: Color) -> void:
	transforms.append(Transform3D(at.basis.scaled_local(size), at.origin))
	colors.append(tint)
