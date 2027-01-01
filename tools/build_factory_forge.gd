extends RefCounted
## Collects coloured solids into one mesh. Vertex colour carries the paint and the baked shade.
## Alpha 0 marks what takes the player colour. UV.x is gloss and UV.y is glow.
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var finish := PackedVector2Array()
## Slightly inside each face, so the shade is not read from within a neighbour.
var samples := PackedVector3Array()
var index := PackedInt32Array()
var frame := Transform3D.IDENTITY
var gloss := 0.0
var glow := 0.0
var tinted := false

func facet(shape: PackedVector3Array, facing: PackedVector3Array, color: Color) -> void:
	var center := Vector3.ZERO
	for point in shape:
		center += point
	center /= shape.size()
	var first := points.size()
	var paint := Color(color, 0.0 if tinted else 1.0)
	for i in shape.size():
		var normal := (frame.basis * facing[i]).normalized()
		points.append(frame * shape[i])
		normals.append(normal)
		colors.append(paint)
		finish.append(Vector2(gloss, glow))
		samples.append(frame * shape[i].lerp(center, 0.18) + normal * 0.02)
	for i in range(1, shape.size() - 1):
		var up := (shape[i] - shape[0]).cross(shape[i + 1] - shape[0])
		if up.length_squared() < 1e-14:
			continue
		if up.dot(facing[0] + facing[i] + facing[i + 1]) > 0.0:
			index.append_array([first, first + i + 1, first + i])
		else:
			index.append_array([first, first + i, first + i + 1])

func flat(shape: PackedVector3Array, normal: Vector3, color: Color) -> void:
	var facing := PackedVector3Array()
	facing.resize(shape.size())
	facing.fill(normal)
	facet(shape, facing, color)

## The bevel takes the normals of both faces, so edges look rounded with few triangles.
func box(at: Vector3, size: Vector3, color: Color, bevel := 0.025, turn := Basis.IDENTITY) -> void:
	var kept := frame
	frame = frame * Transform3D(turn, at)
	var half := size * 0.5
	var cut := minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.8)
	if cut < 0.008:
		cut = 0.0
	for a in 3:
		var u := (a + 1) % 3
		var v := (a + 2) % 3
		for s in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[a] = s
			var shape := PackedVector3Array()
			for turned: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var point := Vector3.ZERO
				point[a] = s * half[a]
				point[u] = turned.x * (half[u] - cut)
				point[v] = turned.y * (half[v] - cut)
				shape.append(point)
			flat(shape, normal, color)
	if cut > 0.0:
		for a in 3:
			var u := (a + 1) % 3
			var v := (a + 2) % 3
			for su in [-1.0, 1.0]:
				for sv in [-1.0, 1.0]:
					var one := Vector3.ZERO
					one[u] = su
					var two := Vector3.ZERO
					two[v] = sv
					var on_u := Vector3.ZERO
					on_u[u] = su * half[u]
					on_u[v] = sv * (half[v] - cut)
					var on_v := Vector3.ZERO
					on_v[u] = su * (half[u] - cut)
					on_v[v] = sv * half[v]
					var along := Vector3.ZERO
					along[a] = half[a] - cut
					facet([on_u - along, on_u + along, on_v + along, on_v - along], [one, one, two, two], color)
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var far := Vector3(sx * half.x, sy * half.y, sz * half.z)
					var back := Vector3(sx, sy, sz) * cut
					facet([far - Vector3(0, back.y, back.z), far - Vector3(back.x, 0, back.z), far - Vector3(back.x, back.y, 0)], [Vector3(sx, 0, 0), Vector3(0, sy, 0), Vector3(0, 0, sz)], color)
	frame = kept

## Turns a profile of (radius, height) around the vertical axis.
func lathe(at: Vector3, profile: Array, color: Color, sides := 12, turn := Basis.IDENTITY, bands := {}) -> void:
	var kept := frame
	frame = frame * Transform3D(turn, at)
	for i in profile.size() - 1:
		var low: Vector2 = profile[i]
		var high: Vector2 = profile[i + 1]
		var slope := Vector2(high.y - low.y, low.x - high.x).normalized()
		for j in sides:
			var a := TAU * j / sides
			var b := TAU * (j + 1) / sides
			var da := Vector3(sin(a), 0, cos(a))
			var db := Vector3(sin(b), 0, cos(b))
			var na := da * slope.x + Vector3.UP * slope.y
			var nb := db * slope.x + Vector3.UP * slope.y
			var up_low := Vector3.UP * low.y
			var up_high := Vector3.UP * high.y
			if low.x < 0.0001:
				facet([up_low, da * high.x + up_high, db * high.x + up_high], [na, na, nb], bands.get(i, color))
			elif high.x < 0.0001:
				facet([da * low.x + up_low, db * low.x + up_low, up_high], [na, nb, nb], bands.get(i, color))
			else:
				facet([da * low.x + up_low, db * low.x + up_low, db * high.x + up_high, da * high.x + up_high], [na, nb, nb, na], bands.get(i, color))
	frame = kept

func drum(at: Vector3, radius: float, height: float, color: Color, sides := 12, turn := Basis.IDENTITY, bevel := 0.02) -> void:
	var cut := minf(bevel, minf(radius, height) * 0.4)
	lathe(at, [Vector2(0, 0), Vector2(radius - cut, 0), Vector2(radius, cut), Vector2(radius, height - cut), Vector2(radius - cut, height), Vector2(0, height)], color, sides, turn)

## A flat outline facing +Z with thickness around the plane.
func extrude(at: Vector3, outline: PackedVector2Array, depth: float, color: Color, bevel := 0.02, turn := Basis.IDENTITY, side: Variant = null) -> void:
	var kept := frame
	frame = frame * Transform3D(turn, at)
	var rim: Color = color if side == null else side
	if Geometry2D.is_polygon_clockwise(outline):
		outline.reverse()
	var count := outline.size()
	var outward := PackedVector2Array()
	var inset := PackedVector2Array()
	for i in count:
		var before := (outline[i] - outline[(i - 1 + count) % count]).normalized()
		var after := (outline[(i + 1) % count] - outline[i]).normalized()
		var normal := (Vector2(before.y, -before.x) + Vector2(after.y, -after.x)).normalized()
		outward.append(normal)
		inset.append(outline[i] - normal * bevel / maxf(0.5, normal.dot(Vector2(before.y, -before.x))))
	var cover := Geometry2D.triangulate_polygon(inset)
	var half := depth * 0.5
	for s in [-1.0, 1.0]:
		var normal := Vector3(0, 0, s)
		for i in range(0, cover.size(), 3):
			var shape := PackedVector3Array()
			for j in 3:
				shape.append(Vector3(inset[cover[i + j]].x, inset[cover[i + j]].y, s * half))
			flat(shape, normal, color)
		for i in count:
			var j := (i + 1) % count
			var ni := Vector3(outward[i].x, outward[i].y, 0)
			var nj := Vector3(outward[j].x, outward[j].y, 0)
			facet([Vector3(inset[i].x, inset[i].y, s * half), Vector3(inset[j].x, inset[j].y, s * half), Vector3(outline[j].x, outline[j].y, s * (half - bevel)), Vector3(outline[i].x, outline[i].y, s * (half - bevel))], [normal, normal, nj, ni], rim)
	for i in count:
		var j := (i + 1) % count
		var flat_normal := (outline[j] - outline[i]).normalized()
		var out := Vector3(flat_normal.y, -flat_normal.x, 0)
		var ni := Vector3(outward[i].x, outward[i].y, 0)
		var nj := Vector3(outward[j].x, outward[j].y, 0)
		if ni.dot(out) < 0.8:
			ni = out
			nj = out
		facet([Vector3(outline[i].x, outline[i].y, half - bevel), Vector3(outline[j].x, outline[j].y, half - bevel), Vector3(outline[j].x, outline[j].y, bevel - half), Vector3(outline[i].x, outline[i].y, bevel - half)], [ni, nj, nj, ni], rim)
	frame = kept

func pipe(path: PackedVector3Array, radius: float, color: Color, sides := 6, closed := false) -> void:
	var count := path.size()
	var rings: Array[PackedVector3Array] = []
	var side := Vector3.ZERO
	for i in count:
		var before := path[(i - 1 + count) % count] if closed or i > 0 else path[i]
		var after := path[(i + 1) % count] if closed or i < count - 1 else path[i]
		var along := (after - before).normalized()
		if side == Vector3.ZERO:
			side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT)
		side = (side - along * side.dot(along)).normalized()
		var other := along.cross(side)
		var ring := PackedVector3Array()
		for j in sides:
			var angle := TAU * j / sides
			ring.append(side * cos(angle) + other * sin(angle))
		rings.append(ring)
	for i in (count if closed else count - 1):
		var next := (i + 1) % count
		for j in sides:
			var k := (j + 1) % sides
			facet([path[i] + rings[i][j] * radius, path[i] + rings[i][k] * radius, path[next] + rings[next][k] * radius, path[next] + rings[next][j] * radius], [rings[i][j], rings[i][k], rings[next][k], rings[next][j]], color)
	if not closed:
		for end in [0, count - 1]:
			var cap := PackedVector3Array()
			for j in sides:
				cap.append(path[end] + rings[end][j] * radius)
			flat(cap, (path[end] - path[1 if end == 0 else count - 2]).normalized(), color)

## Skin over a row of sections with the same number of points.
func loft(sections: Array, color: Color) -> void:
	var rows := sections.size()
	var columns: int = sections[0].size()
	var smooth: Array[PackedVector3Array] = []
	var middle := Vector3.ZERO
	for section: PackedVector3Array in sections:
		for point in section:
			middle += point / (rows * columns)
	for i in rows:
		var line := PackedVector3Array()
		for j in columns:
			var along: Vector3 = sections[mini(i + 1, rows - 1)][j] - sections[maxi(i - 1, 0)][j]
			var across: Vector3 = sections[i][mini(j + 1, columns - 1)] - sections[i][maxi(j - 1, 0)]
			var normal := along.cross(across).normalized()
			line.append(normal if normal.dot(sections[i][j] - middle) > 0.0 else -normal)
		smooth.append(line)
	for i in rows - 1:
		for j in columns - 1:
			facet([sections[i][j], sections[i][j + 1], sections[i + 1][j + 1], sections[i + 1][j]], [smooth[i][j], smooth[i][j + 1], smooth[i + 1][j + 1], smooth[i + 1][j]], color)

func glyph(at: Vector3, text: String, height: float, color: Color, turn := Basis.IDENTITY) -> void:
	var letters := TextMesh.new()
	letters.font = preload("res://scripts/ui/sports_theme.gd").DISPLAY
	letters.text = text
	letters.font_size = 64
	letters.pixel_size = height / 64.0
	letters.depth = 0.0
	letters.curve_step = 4.0
	var arrays := letters.surface_get_arrays(0)
	var shape: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := frame
	frame = frame * Transform3D(turn, at)
	for i in range(0, order.size(), 3):
		flat([shape[order[i]], shape[order[i + 1]], shape[order[i + 2]]], Vector3.BACK, color)
	frame = kept

static func rounded(size: Vector2, radius: float, steps := 3) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for corner in 4:
		var middle := Vector2(1 if corner in [0, 3] else -1, 1 if corner < 2 else -1) * (size * 0.5 - Vector2.ONE * radius)
		for i in steps + 1:
			outline.append(middle + Vector2.from_angle(PI * 0.5 * (corner + float(i) / steps)) * radius)
	return outline

static func circle(radius: float, sides := 16) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for i in sides:
		outline.append(Vector2.from_angle(TAU * i / sides) * radius)
	return outline

static func arch(from: Vector3, to: Vector3, height: float, steps := 8) -> PackedVector3Array:
	var path := PackedVector3Array()
	for i in steps + 1:
		var part := float(i) / steps
		path.append(from.lerp(to, 0.5 - 0.5 * cos(PI * part)) + Vector3.UP * sin(PI * part) * height)
	return path

## Everything solid, with a ground plane, for the shade rays.
func blockers(ground := true) -> TriangleMesh:
	var faces := PackedVector3Array()
	for i in index:
		faces.append(points[i])
	if ground:
		var a := Vector3(-60, -0.005, -60)
		var b := Vector3(60, -0.005, -60)
		var c := Vector3(60, -0.005, 60)
		var d := Vector3(-60, -0.005, 60)
		faces.append_array([a, b, c, a, c, d])
	var solid := TriangleMesh.new()
	solid.create_from_faces(faces)
	return solid

static func dome(rays: int) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in rays:
		var up := sqrt(1.0 - (i + 0.5) / rays)
		var angle := i * 2.39996
		result.append(Vector3(cos(angle) * sqrt(1.0 - up * up), up, sin(angle) * sqrt(1.0 - up * up)))
	return result

## How open a point is, from 0 to 1.
static func openness(solid: TriangleMesh, at: Vector3, normal: Vector3, rays: PackedVector3Array, reach: float) -> float:
	var side := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.8 else Vector3.BACK).normalized()
	var turned := Basis(side, normal, side.cross(normal))
	var hidden := 0.0
	for ray in rays:
		var hit := solid.intersect_ray(at, turned * ray)
		if not hit.is_empty():
			hidden += maxf(0.0, 1.0 - at.distance_to(hit.position) / reach)
	return 1.0 - hidden / rays.size()

func shade(strength := 0.7, reach := 1.1, rays := 20, ground := true) -> void:
	var solid := blockers(ground)
	var spread := dome(rays)
	for i in points.size():
		if finish[i].y > 0.0:
			continue
		var open := openness(solid, samples[i], normals[i], spread, reach)
		var dark := 1.0 - strength * (1.0 - open)
		# Shade leans to blue.
		colors[i] = Color(colors[i].r * dark, colors[i].g * lerpf(dark, 1.0, 0.06), colors[i].b * lerpf(dark, 1.0, 0.16), colors[i].a)

func append(other: RefCounted, pose: Transform3D) -> void:
	var first := points.size()
	var placed := frame * pose
	for i in other.points.size():
		points.append(placed * other.points[i])
		normals.append((placed.basis * other.normals[i]).normalized())
		samples.append(placed * other.samples[i])
	colors.append_array(other.colors)
	finish.append_array(other.finish)
	for i: int in other.index:
		index.append(first + i)

func commit() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = finish
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
