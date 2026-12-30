extends RefCounted
## Offline batching only. Leave collision nodes, route markers and scripts in place.
static func group(parent: Node3D, sources: Array[MeshInstance3D], cell_size: float) -> void:
	var groups := {}
	for part in sources:
		var pose := part.transform
		if part.get_parent()!=parent:
			pose = part.get_parent().transform*pose
		var cell := Vector2i(floori(pose.origin.x/cell_size),floori(pose.origin.z/cell_size))
		var key := [cell,part.mesh,part.material_override]
		if not groups.has(key): groups[key] = []
		groups[key].append([part,pose])
	for entries: Array in groups.values():
		if entries.size()<2: continue
		var first: MeshInstance3D = entries[0][0]
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = first.mesh
		instances.instance_count = entries.size()
		var batch := MultiMeshInstance3D.new()
		batch.material_override = first.material_override
		for i in entries.size():
			instances.set_instance_transform(i,entries[i][1])
			entries[i][0].free()
		batch.multimesh = instances
		parent.add_child(batch)
		batch.owner = parent

static func ground_tiles(parent: Node3D, plane: PlaneMesh, arrays: Array, origin: Vector3, material: Material) -> void:
	# Copy the original grid rows and indices, including normals at shared borders.
	var cols := plane.subdivide_width+1
	var rows := plane.subdivide_depth+1
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	const TILE := 48
	for row in range(0,rows,TILE):
		for col in range(0,cols,TILE):
			var width := mini(TILE,cols-col)
			var height := mini(TILE,rows-row)
			var tile := []
			tile.resize(Mesh.ARRAY_MAX)
			var faces := PackedInt32Array()
			tile[Mesh.ARRAY_VERTEX] = PackedVector3Array()
			tile[Mesh.ARRAY_NORMAL] = PackedVector3Array()
			tile[Mesh.ARRAY_COLOR] = PackedColorArray()
			for y in range(row,row+height+1):
				var start := y*(cols+1)+col
				for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR]:
					tile[channel].append_array(arrays[channel].slice(start,start+width+1))
				if y==row+height: break
				var first := (y*cols+col)*6
				for k in range(first,first+width*6):
					var local := indices[k]-row*(cols+1)-col
					@warning_ignore("integer_division")
					faces.append((local/(cols+1))*(width+1)+local%(cols+1))
			tile[Mesh.ARRAY_INDEX] = faces
			var bed := ArrayMesh.new()
			bed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,tile)
			var patch := MeshInstance3D.new()
			patch.mesh = bed
			patch.material_override = material
			patch.position = origin
			parent.add_child(patch)
