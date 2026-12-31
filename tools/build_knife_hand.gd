extends SceneTree
## Packs the fist from sculpt_knife_hand.py. Bones: hand, wrist bend and forearm.
const OUTPUT := "res://assets/characters/knife_hand.res"

func _initialize() -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://.godot/knife-hand.json"))
	var count: int = source.points.size() / 3
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var shade := PackedVector2Array()
	var heights := PackedVector2Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in count:
		points.append(Vector3(source.points[i * 3], source.points[i * 3 + 1], source.points[i * 3 + 2]))
		normals.append(Vector3(source.normals[i * 3], source.normals[i * 3 + 1], source.normals[i * 3 + 2]))
		shade.append(Vector2(source.shade[i * 2], source.shade[i * 2 + 1]))
		heights.append(Vector2(0, 2.4))
		# Zero red selects the limb texture; zero alpha keeps the face layers out.
		colors.append(Color(0, 0, 0, 0))
		bones.append_array([0, 1, 2, 0])
		weights.append_array([source.weights[i * 3], source.weights[i * 3 + 1], source.weights[i * 3 + 2], 0.0])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = shade
	arrays[Mesh.ARRAY_TEX_UV2] = heights
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array(source.faces)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.set_meta("wrist", Vector3(source.wrist[0], source.wrist[1], source.wrist[2]))
	mesh.set_meta("neutral", Vector3(source.neutral[0], source.neutral[1], source.neutral[2]))
	assert(ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS) == OK)
	print("KNIFE HAND SAVED ", mesh.get_aabb())
	quit()
