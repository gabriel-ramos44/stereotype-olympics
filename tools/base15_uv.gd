extends RefCounted
## Offline atlas shared by every Base15 outfit. Scale before charting: Godot
## discards short edges in world units, including the small folded cuffs.
static func unwrap(data: Array, texel: float, face := false) -> Array:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var scale_up := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*100.0),Vector3.ZERO)
	var err := mesh.lightmap_unwrap(scale_up,texel*100.0)
	assert(err == OK and mesh.surface_get_array_index_len(0) == data[Mesh.ARRAY_INDEX].size())
	var mapped := mesh.surface_get_arrays(0)
	mapped[Mesh.ARRAY_TEX_UV] = mapped[Mesh.ARRAY_TEX_UV2]
	mapped[Mesh.ARRAY_TEX_UV2] = null
	if face:
		# Stable frontal coordinates independent of seams in the paint atlas.
		var coords := PackedVector2Array()
		var mask := PackedColorArray()
		for p in mapped[Mesh.ARRAY_VERTEX]:
			coords.append(Vector2(0.5+p.x/0.85,(3.255-p.y)/0.62))
			mask.append(Color(1,1,1,smoothstep(0.05,0.24,p.z)))
		mapped[Mesh.ARRAY_COLOR] = mask
		mapped[Mesh.ARRAY_TEX_UV2] = coords
	return mapped
