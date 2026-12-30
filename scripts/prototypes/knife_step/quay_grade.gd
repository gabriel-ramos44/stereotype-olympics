extends RefCounted
## Shallow grading of the visible paving only. Keep the character controller
## on its flat collider to avoid camera bob and changes to jump distances.
const SPACING := 0.22
const GRADE_SCALE := 1.3

static func shape(slab: MeshInstance3D, crates: Array[Rect2], bank: float, ramp_end: float) -> void:
	var box := slab.mesh as BoxMesh
	var size := Vector2(box.size.x,box.size.z)
	var origin := slab.get_parent_node_3d().position
	var ground := origin.y < 0.0
	var grid := PlaneMesh.new()
	grid.size = size
	grid.subdivide_width = ceili(size.x/SPACING)-1
	grid.subdivide_depth = ceili(size.y/SPACING)-1
	grid.center_offset = Vector3.UP*box.size.y*0.5
	var data := grid.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	if ground:
		# Snap the nearest grid lines to the iron frame, then open both channels.
		var step := size / Vector2(grid.subdivide_width+1, grid.subdivide_depth+1)
		for i in points.size():
			if absf(absf(points[i].x)-1.35) < step.x*0.5:
				points[i].x = signf(points[i].x)*1.35
			if absf(absf(points[i].z)-1.95) < step.y*0.5:
				points[i].z = signf(points[i].z)*1.95
		var paving := PackedInt32Array()
		for i in range(0,indices.size(),3):
			var center := (points[indices[i]]+points[indices[i+1]]+points[indices[i+2]])/3.0
			if absf(center.x) >= 1.35 or absf(center.z) <= 1.95:
				paving.append(indices[i])
				paving.append(indices[i+1])
				paving.append(indices[i+2])
		indices = paving
	for i in points.size():
		var local := Vector2(points[i].x,points[i].z)
		var p := local+Vector2(origin.x,origin.z)
		var margin := size*0.5-local.abs()
		var clearance := minf(margin.x,margin.y)
		if ground:
			# Leave the canal, kerbs, ramp toes and cargo foundations level.
			clearance = minf(clearance,maxf(absf(p.x)-1.54,1.83-absf(p.y)))
			clearance = minf(clearance,maxf(bank-absf(p.x),absf(p.y)-ramp_end))
			for rect in crates:
				clearance = minf(clearance,p.distance_to(p.clamp(rect.position,rect.end)))
		var grade := 0.017*sin(1.21*p.x+0.74*p.y)+0.012*cos(1.54*p.y-0.67*p.x)
		grade += 0.006*sin(2.31*p.x-1.73*p.y)
		points[i].y += GRADE_SCALE*grade*smoothstep(0.32,1.32,clearance)
	# Average the triangle normals so reflections flow across the grid.
	normals.fill(Vector3.ZERO)
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var normal := (points[c]-points[a]).cross(points[b]-points[a])
		normals[a] += normal
		normals[b] += normal
		normals[c] += normal
	for i in normals.size():
		normals[i] = normals[i].normalized()
	if not ground:
		# Preserve the vertical retaining faces without a second flat top.
		var sides := box.surface_get_arrays(0)
		var offset := points.size()
		points.append_array(sides[Mesh.ARRAY_VERTEX])
		normals.append_array(sides[Mesh.ARRAY_NORMAL])
		for idx in sides[Mesh.ARRAY_INDEX]:
			if sides[Mesh.ARRAY_NORMAL][idx].y < 0.5:
				indices.append(offset+idx)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	slab.mesh = mesh
