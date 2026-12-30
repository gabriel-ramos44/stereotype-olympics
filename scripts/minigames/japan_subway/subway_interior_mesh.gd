extends RefCounted
## Small bevels for the carriage's upholstered and molded pieces. Built once per size.

static func padded_box(size: Vector3, radius: float, loft := 0.0) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Sweep a rounded rectangle around a quarter-circle lip on either face.
	# Explicit normals keep the large flat caps free of triangular shading.
	var bevel := minf(radius * 0.77, size.y * 0.46)
	var half := size * 0.5
	var center := Vector2(half.x-radius,half.z-radius)
	const COUNT := 28
	for level in 8:
		var angle := (level-3 if level<4 else level-4)*PI/6.0
		var y := signf(level-3.5)*(half.y-bevel)+sin(angle)*bevel
		for i in COUNT:
			var corner := floori(i/7.0)
			var theta := (corner+(i%7)/6.0)*PI*0.5
			var radial := Vector2(cos(theta),sin(theta))
			var pos := center*Vector2.from_angle((corner+.5)*PI*.5).sign()+radial*(radius-bevel+bevel*cos(angle))
			tool.set_normal(Vector3(radial.x*cos(angle),sin(angle),radial.y*cos(angle)))
			tool.add_vertex(Vector3(pos.x,y,pos.y))
	for side in [-1.0,1.0]:
		tool.set_normal(Vector3.UP*side)
		tool.add_vertex(Vector3.UP*(half.y*side+maxf(side,0.0)*loft))
	# Carry the rounded perimeter into a gently convex upholstered face.
	const BANDS := 5
	if loft > 0.0:
		for band in range(1,BANDS+1):
			var t := float(band)/(BANDS+1)
			for i in COUNT:
				var corner := floori(i/7.0)
				var theta := (corner+(i%7)/6.0)*PI*0.5
				var rim := center*Vector2.from_angle((corner+.5)*PI*.5).sign()+Vector2.from_angle(theta)*(radius-bevel)
				var slope := loft*6.0*t*(1.0-t)/rim.length_squared()
				tool.set_normal(Vector3(rim.x*slope,1.0,rim.y*slope).normalized())
				var pos := rim*(1.0-t)
				tool.add_vertex(Vector3(pos.x,half.y+loft*smoothstep(0.0,1.0,t),pos.y))
	for i in COUNT:
		var j := (i+1)%COUNT
		for level in 7:
			var a := level*COUNT+i
			var b := level*COUNT+j
			for index in [a,b,a+COUNT,b,b+COUNT,a+COUNT]:
				tool.add_index(index)
		var outer := 7*COUNT
		if loft > 0.0:
			for band in BANDS:
				var inner := (8+band)*COUNT+2
				for idx in [outer+i,outer+j,inner+i,outer+j,inner+j,inner+i]:
					tool.add_index(idx)
				outer = inner
		for index in [8*COUNT,j,i,8*COUNT+1,outer+i,outer+j]:
			tool.add_index(index)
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

# Quarter-circle tube, from an upright to the horizontal crossbar.
static func rail_bend(radius: float, gauge: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 20
	const STEPS := 12
	for i in STEPS+1:
		var angle := PI*0.5*i/STEPS
		var radial := Vector3(cos(angle),sin(angle),0)
		var center := (radial-Vector3.RIGHT)*radius
		for j in SIDES:
			var phase := TAU*j/SIDES
			var normal := radial*cos(phase)+Vector3.BACK*sin(phase)
			tool.set_normal(normal)
			tool.add_vertex(center+normal*gauge)
	for i in STEPS:
		for j in SIDES:
			var a := i*SIDES+j
			var b := i*SIDES+(j+1)%SIDES
			for idx in [a,b,a+SIDES,b,b+SIDES,a+SIDES]:
				tool.add_index(idx)
	return tool.commit()
