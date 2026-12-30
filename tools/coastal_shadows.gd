extends RefCounted
## Build position-only depth geometry. Keep original triangles and winding,
## welding vertices split by UVs, normals and material seams.
static func append_depth(st: SurfaceTool, mesh: Mesh, surface: int, transform: Transform3D) -> void:
	var data := mesh.surface_get_arrays(surface)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	if data[Mesh.ARRAY_INDEX] == null:
		for v in vertices:
			st.add_vertex(transform*v)
	else:
		for i in data[Mesh.ARRAY_INDEX]:
			st.add_vertex(transform*vertices[i])

# Static course parts share shadow draws per sector, while the visible
# materials retain their original local coordinates and individual culling.
static func group_piers(course: Node3D) -> void:
	var sectors := {}
	for part: MeshInstance3D in course.find_children("*","MeshInstance3D",true,false):
		if part.name not in ["Mesh","Pier","PaintedEdge","StartingRail"]: continue
		var pose := part.transform
		var parent := part.get_parent()
		while parent != course:
			pose = parent.transform*pose
			parent = parent.get_parent()
		var cell := Vector2i(floori(pose.origin.x/18.),floori(pose.origin.z/18.))
		if not sectors.has(cell):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			sectors[cell] = st
		append_depth(sectors[cell],part.mesh,0,pose)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for cell in sectors:
		var st: SurfaceTool = sectors[cell]
		st.index()
		var node := MeshInstance3D.new()
		node.name = "PierShadow_%d_%d" % [cell.x,cell.y]
		node.mesh = st.commit()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		course.add_child(node)
		node.owner = course
