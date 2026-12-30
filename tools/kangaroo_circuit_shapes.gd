extends RefCounted
## Immutable polygon-prism meshes and matching convex collision pieces for blockout.
var cache: Dictionary = {}

func eroded_mesh(kind: String, depth: float, stretch: Vector2) -> ArrayMesh:
	var key := "eroded:%s:%s:%s" % [kind,depth,stretch]
	if cache.has(key):
		return cache[key]
	var polygon := outline(kind)
	for index in polygon.size():
		if kind == "fork":
			polygon[index].y -= 1.3
		polygon[index] *= stretch
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for level in 7:
		var ring := PackedVector3Array()
		for index in polygon.size():
			var point := polygon[index]
			var erosion := 1.0 if level == 0 else .92+.035*sin(index*2.71+level*.5)+.025*cos(index*.5+level*1.7)
			ring.append(Vector3(point.x*erosion,-depth*level/6.0,point.y*erosion))
		rings.append(ring)
	var indices := Geometry2D.triangulate_polygon(polygon)
	for index in range(0,indices.size(),3):
		var a := rings[0][indices[index]]
		var b := rings[0][indices[index+1]]
		var c := rings[0][indices[index+2]]
		if (b-a).cross(c-a).y < 0:
			triangle(surface,a,c,b)
		else:
			triangle(surface,a,b,c)
	for level in 6:
		for index in polygon.size():
			var next := (index+1)%polygon.size()
			triangle(surface,rings[level][index],rings[level][next],rings[level+1][index])
			triangle(surface,rings[level][next],rings[level+1][next],rings[level+1][index])
	surface.generate_normals()
	var result := surface.commit()
	cache[key] = result
	return result

func outline(kind: String) -> PackedVector2Array:
	match kind:
		"disc":
			var points := PackedVector2Array()
			for index in 12:
				points.append(Vector2(cos(TAU * index / 12), sin(TAU * index / 12)) * 1.5)
			return points
		"diamond": return PackedVector2Array([Vector2(-1.8,0), Vector2(0,-2.2), Vector2(1.8,0), Vector2(0,2.2)])
		"triangle": return PackedVector2Array([Vector2(-2,1.6), Vector2(0,-2.4), Vector2(2,1.6)])
		"L": return PackedVector2Array([Vector2(-1,-2), Vector2(1,-2), Vector2(1,.5), Vector2(3,.5), Vector2(3,2), Vector2(-1,2)])
		"T": return PackedVector2Array([Vector2(-2.5,-1.8), Vector2(2.5,-1.8), Vector2(2.5,-.3), Vector2(.7,-.3), Vector2(.7,2.4), Vector2(-.7,2.4), Vector2(-.7,-.3), Vector2(-2.5,-.3)])
		"fork": return PackedVector2Array([Vector2(-2.4,-2), Vector2(-.8,-2), Vector2(-.8,.7), Vector2(.8,.7), Vector2(.8,-2), Vector2(2.4,-2), Vector2(2.4,2), Vector2(-2.4,2)])
		"beam": return PackedVector2Array([Vector2(-.65,-2.8), Vector2(.65,-2.8), Vector2(.65,2.8), Vector2(-.65,2.8)])
		"cross": return PackedVector2Array([Vector2(-.65,-2.7), Vector2(.65,-2.7), Vector2(.65,-.65), Vector2(2.7,-.65), Vector2(2.7,.65), Vector2(.65,.65), Vector2(.65,2.7), Vector2(-.65,2.7), Vector2(-.65,.65), Vector2(-2.7,.65), Vector2(-2.7,-.65), Vector2(-.65,-.65)])
		"ramp": return PackedVector2Array([Vector2(-1.4,-2), Vector2(1.4,-2), Vector2(1.4,2), Vector2(-1.4,2)])
	return PackedVector2Array()

func triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Godot renders clockwise front faces; keep hard edges on the structural blockout.
	surface.set_smooth_group(-1)
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)

func resources(kind: String, depth: float, stretch := Vector2.ONE) -> Dictionary:
	var key := "%s:%s:%s" % [kind, depth, stretch]
	if cache.has(key):
		return cache[key]
	var polygon := outline(kind)
	for index in polygon.size():
		if kind == "fork":
			polygon[index].y -= 1.3 # Landing marker sits on the solid connecting spine.
		polygon[index] *= stretch
	var indices := Geometry2D.triangulate_polygon(polygon)
	assert(not indices.is_empty())
	var top := PackedVector3Array()
	var bottom := PackedVector3Array()
	for point in polygon:
		# The ramp rises 1.0 m over its four-metre length; other tops stay level.
		top.append(Vector3(point.x, -point.y * .25 if kind == "ramp" else 0.0, point.y))
		bottom.append(Vector3(point.x, -depth, point.y))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var collisions: Array[ConvexPolygonShape3D] = []
	for index in range(0, indices.size(), 3):
		var a := indices[index]
		var b := indices[index + 1]
		var c := indices[index + 2]
		if (top[b] - top[a]).cross(top[c] - top[a]).y < 0:
			var swap := b
			b = c
			c = swap
		triangle(surface, top[a], top[b], top[c])
		triangle(surface, top[a]-Vector3.UP*.48, top[c]-Vector3.UP*.48, top[b]-Vector3.UP*.48)
		var shape := ConvexPolygonShape3D.new()
		shape.points = PackedVector3Array([top[a],top[b],top[c],bottom[a],bottom[b],bottom[c]])
		collisions.append(shape)
	for index in polygon.size():
		var next := (index + 1) % polygon.size()
		# Keep original collision depth, but build only the visible timber fascia.
		triangle(surface, top[index], top[next], top[index]-Vector3.UP*.48)
		triangle(surface, top[next], top[next]-Vector3.UP*.48, top[index]-Vector3.UP*.48)
	surface.generate_normals()
	var result := {"mesh": surface.commit(), "collisions": collisions}
	cache[key] = result
	return result
