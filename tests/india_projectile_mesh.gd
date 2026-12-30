extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var factory = preload("res://scripts/projectile_visual.gd")
	var material := StandardMaterial3D.new()
	var result = factory.create(material)
	var combined: Mesh = result.get_child(0).mesh
	var expected := PackedVector3Array()
	for i in 4:
		var transform := Transform3D(Basis.from_scale(Vector3(1,0.52,0.85)),Vector3(0.009*i*i,-0.10+i*0.078,0))
		var a = factory.coil_meshes[i].get_mesh_arrays()
		for index in a[Mesh.ARRAY_INDEX]:
			expected.append(transform*a[Mesh.ARRAY_VERTEX][index])
	var actual = combined.surface_get_arrays(0)
	var vertices = actual[Mesh.ARRAY_VERTEX]
	var indices = actual[Mesh.ARRAY_INDEX]
	var count: int = vertices.size() if indices.is_empty() else indices.size()
	assert(count==expected.size())
	for i in count:
		assert(vertices[i if indices.is_empty() else indices[i]].is_equal_approx(expected[i]))
	assert(result.get_child_count()==1 and combined.get_surface_count()==1)
	assert(result.get_child(0).material_override==material)
	result.free()
	print("PASS: every projectile triangle preserves its original position and material")
	print("TEST_RESULT: PASS")
	quit()
