extends RefCounted
## Authoring only. Builds one mesh from bevelled boxes, tapered tubes and lofts, with the data prop.gdshader reads.
enum {PLAIN, WOOD, METAL, GOLD}
var tool := SurfaceTool.new()
var finish := PLAIN
var painted := false
## Applied to every piece.
var frame := Transform3D.IDENTITY
var count := 0
var rng := RandomNumberGenerator.new()

func _init() -> void:
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 41

func vertex(at: Vector3, normal: Vector3, color: Color, uv: Vector2) -> void:
	tool.set_color(color)
	tool.set_normal((frame.basis.inverse().transposed() * normal).normalized())
	tool.set_uv(uv)
	tool.set_uv2(Vector2(finish, float(painted)))
	tool.add_vertex(frame * at)
	count += 1

## Convex face seen from the side of "out".
func face(points: Array, out: Vector3, color: Color, uv := Vector2.ZERO, along := Vector3.ZERO) -> void:
	var normal := Vector3.ZERO
	for i in range(1, points.size() - 1):
		normal += (points[i] - points[0]).cross(points[i + 1] - points[0])
	if normal.length_squared() < 1e-10:
		return
	normal = normal.normalized()
	var list := points
	# The front of a triangle is clockwise.
	if normal.dot(out) > 0.0:
		list = points.duplicate()
		list.reverse()
	else:
		normal = -normal
	if along == Vector3.ZERO:
		along = (points[1] - points[0]).normalized()
	var across := normal.cross(along)
	for i in range(1, list.size() - 1):
		for k in [0, i, i + 1]:
			vertex(list[k], normal, color, uv + Vector2(list[k].dot(along), list[k].dot(across)))

func box(centre: Vector3, size: Vector3, color: Color, bevel := 0.03, basis := Basis.IDENTITY) -> void:
	var half := size * 0.5
	bevel = minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.6)
	var long := Vector3.RIGHT if size.x >= size.y and size.x >= size.z else (Vector3.UP if size.y >= size.z else Vector3.BACK)
	var uv := Vector2(rng.randf(), rng.randf()) * 30.0
	var at := func(signs: Vector3, axis: int) -> Vector3:
		var inner := half - Vector3.ONE * bevel
		inner[axis] = half[axis]
		return centre + basis * (signs * inner)
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for s in [-1.0, 1.0]:
			var corners := []
			for pair in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var signs := Vector3.ZERO
				signs[axis] = s
				signs[u] = pair.x
				signs[v] = pair.y
				corners.append(at.call(signs, axis))
			var out := Vector3.ZERO
			out[axis] = s
			face(corners, basis * out, color, uv, basis * long)
			if bevel <= 0.0:
				continue
			for t in [-1.0, 1.0]:
				var edge := []
				for w in [-1.0, 1.0]:
					var signs := Vector3.ZERO
					signs[axis] = s
					signs[u] = t
					signs[v] = w
					edge.append(at.call(signs, axis))
				for w in [1.0, -1.0]:
					var signs := Vector3.ZERO
					signs[axis] = s
					signs[u] = t
					signs[v] = w
					edge.append(at.call(signs, u))
				var slope := Vector3.ZERO
				slope[axis] = s
				slope[u] = t
				face(edge, basis * slope, color.lightened(0.10), uv, basis * long)
	if bevel > 0.0:
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					var signs := Vector3(x, y, z)
					face([at.call(signs, 0), at.call(signs, 1), at.call(signs, 2)], basis * signs, color.lightened(0.10), uv)

## Beam between two points.
func beam(a: Vector3, b: Vector3, thick: Vector2, color: Color, bevel := 0.02) -> void:
	var along := (b - a).normalized()
	var side := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
	box((a + b) * 0.5, Vector3(thick.x, thick.y, a.distance_to(b)), color, bevel, Basis(side, along.cross(side) * -1.0, along))

func tube(a: Vector3, b: Vector3, r1: float, r2: float, color: Color, sides := 10, caps := true) -> void:
	var along := (b - a).normalized()
	var x := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
	var y := along.cross(x)
	var length := a.distance_to(b)
	var uv := Vector2(rng.randf(), rng.randf()) * 30.0
	for i in sides:
		var quad := []
		for k in [[i, 0], [i + 1, 0], [i + 1, 1], [i, 1]]:
			var angle: float = TAU * k[0] / sides
			var out: Vector3 = x * cos(angle) + y * sin(angle)
			quad.append([(b + out * r2) if k[1] else (a + out * r1), out + along * (r1 - r2) / length, uv + Vector2(length * k[1], angle * (r1 + r2) * 0.5)])
		var flip: bool = (quad[1][0] - quad[0][0]).cross(quad[2][0] - quad[0][0]).dot(quad[0][1]) > 0.0
		for k in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
			vertex(quad[k][0], quad[k][1], color, quad[k][2])
	if caps:
		for end in [[a, r1, -along], [b, r2, along]]:
			if end[1] > 0.005:
				face(range(sides).map(func(i): return end[0] + (x * cos(TAU * i / sides) + y * sin(TAU * i / sides)) * end[1]), end[2], color.lightened(0.05), uv)

## Skin over cross sections with the same number of points. "centre" tells the inside. Smooth inside each strip of the loft.
func loft(rings: Array, colors: Array, closed: bool, inward := false, sharp := false) -> void:
	var points: int = rings[0].size()
	var strips: int = points if closed else points - 1
	for s in strips:
		var travelled := 0.0
		for i in rings.size() - 1:
			var a: Vector3 = rings[i][s]
			var b: Vector3 = rings[i][(s + 1) % points]
			var c: Vector3 = rings[i + 1][(s + 1) % points]
			var d: Vector3 = rings[i + 1][s]
			var middle := Vector3.ZERO
			for ring in [rings[i], rings[i + 1]]:
				for point in ring:
					middle += point / (points * 2.0)
			var normal := strip_normal(rings, i, s, middle)
			if inward:
				normal = -normal
			var first := normal if sharp or i == 0 else (normal + strip_normal(rings, i - 1, s, middle) * (-1.0 if inward else 1.0)).normalized()
			var last := normal if sharp or i == rings.size() - 2 else (normal + strip_normal(rings, i + 1, s, middle) * (-1.0 if inward else 1.0)).normalized()
			var step := a.distance_to(d)
			var wide := a.distance_to(b)
			var at := [[a, first, Vector2(travelled, s * 0.7)], [b, first, Vector2(travelled, s * 0.7 + wide)], [c, last, Vector2(travelled + step, s * 0.7 + wide)], [d, last, Vector2(travelled + step, s * 0.7)]]
			travelled += step
			for order in [[0, 1, 2], [0, 2, 3]]:
				var flat: Vector3 = (at[order[1]][0] - at[order[0]][0]).cross(at[order[2]][0] - at[order[0]][0])
				if flat.length_squared() < 1e-10:
					continue
				if flat.dot(normal) > 0.0:
					order = [order[0], order[2], order[1]]
				for k in order:
					vertex(at[k][0], at[k][1], colors[s % colors.size()], at[k][2])

func strip_normal(rings: Array, i: int, s: int, middle: Vector3) -> Vector3:
	var points: int = rings[0].size()
	var a: Vector3 = rings[i][s]
	var b: Vector3 = rings[i][(s + 1) % points]
	var c: Vector3 = rings[i + 1][(s + 1) % points]
	var d: Vector3 = rings[i + 1][s]
	var normal := (c - a).cross(d - b).normalized()
	return normal if normal.dot((a + b + c + d) * 0.25 - middle) > 0.0 else -normal

func mesh() -> ArrayMesh:
	tool.index()
	return tool.commit()
