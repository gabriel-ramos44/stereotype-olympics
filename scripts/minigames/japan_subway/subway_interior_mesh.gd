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

static func triangular_grip() -> ArrayMesh:
	# Round each corner and extrude the molded handle in the XY plane.
	var corners := [Vector2(0, 0.10), Vector2(-0.10, -0.075), Vector2(0.10, -0.075)]
	var path := PackedVector2Array()
	for i in range(3):
		var corner: Vector2 = corners[i]
		var start := corner.lerp(corners[(i + 2) % 3], 0.18)
		var end := corner.lerp(corners[(i + 1) % 3], 0.18)
		for j in range(5):
			var t := j / 4.0
			path.append(start.lerp(corner, t).lerp(corner.lerp(end, t), t))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(path.size()):
		var a := path[i]
		var b := path[(i + 1) % path.size()]
		var front := Vector3(0, 0, 0.018)
		var outer_a := Vector3(a.x, a.y, 0)
		var outer_b := Vector3(b.x, b.y, 0)
		var inner_a := outer_a * 0.65
		var inner_b := outer_b * 0.65
		quad(tool, outer_a + front, outer_b + front, inner_b + front, inner_a + front)
		quad(tool, inner_a - front, inner_b - front, outer_b - front, outer_a - front)
		quad(tool, outer_a - front, outer_b - front, outer_b + front, outer_a + front)
		quad(tool, inner_a + front, inner_b + front, inner_b - front, inner_a - front)
	tool.generate_normals()
	return tool.commit()

static func quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	triangle(tool, a, b, c)
	triangle(tool, a, c, d)

static func triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.add_vertex(a)
	tool.add_vertex(c)
	tool.add_vertex(b)
