extends RefCounted
## Small bevels for the carriage's upholstered and molded pieces. Built once per size.

static func padded_box(size: Vector3, radius: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	var bevel := minf(radius * 0.4, size.y * 0.24)
	for level in range(4):
		var inset := bevel if level == 0 or level == 3 else 0.0
		var y: float = [-size.y * 0.5, -size.y * 0.5 + bevel, size.y * 0.5 - bevel, size.y * 0.5][level]
		var ring := PackedVector3Array()
		for corner in range(4):
			var angle := float(corner) * PI * 0.5
			var center := Vector2(cos(angle + PI * 0.25), sin(angle + PI * 0.25)).sign() * (Vector2(size.x, size.z) * 0.5 - Vector2.ONE * radius)
			for step in range(4):
				var theta := angle + float(step) / 3.0 * PI * 0.5
				var point := center + Vector2(cos(theta), sin(theta)) * (radius - inset)
				ring.append(Vector3(point.x, y, point.y))
		rings.append(ring)
	for level in range(3):
		for i in range(16):
			var j := (i + 1) % 16
			triangle(tool, rings[level][i], rings[level + 1][i], rings[level][j])
			triangle(tool, rings[level][j], rings[level + 1][i], rings[level + 1][j])
	for i in range(16):
		var j := (i + 1) % 16
		triangle(tool, Vector3(0, -size.y * 0.5, 0), rings[0][i], rings[0][j])
		triangle(tool, Vector3(0, size.y * 0.5, 0), rings[3][j], rings[3][i])
	tool.generate_normals()
	return tool.commit()

static func triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.add_vertex(a)
	tool.add_vertex(c)
	tool.add_vertex(b)
