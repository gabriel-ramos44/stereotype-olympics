extends RefCounted
## Offline construction of indexed, vertex-tinted scenery. UV.x selects the finish.
enum Finish { MATTE, WOOD, IRON, CERAMIC, LEAF, DOOR, PLASTER }
var builder := SurfaceTool.new()
var frame := Transform3D.IDENTITY

func _init() -> void:
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)

func mesh() -> ArrayMesh:
	builder.index()
	return builder.commit()

func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, finish := Finish.MATTE) -> void:
	var n := (b-a).cross(c-a).normalized()
	builder.set_color(tint)
	builder.set_uv(Vector2(finish, 0))
	builder.set_normal(frame.basis*n)
	for p in [a,c,b,a,d,c]:
		builder.add_vertex(frame*p)

func box(center: Vector3, size: Vector3, color: Color, bevel := 0.0, finish := Finish.MATTE, basis := Basis.IDENTITY) -> void:
	var prev := frame
	frame *= Transform3D(basis,center)
	var half := size*.5
	var r := minf(bevel, half[half.min_axis_index()] * .9)
	for i in 3:
		var u := Vector3.ZERO
		var v := Vector3.ZERO
		var w := Vector3.ZERO
		u[i] = 1
		v[(i+1)%3] = 1
		w[(i+2)%3] = 1
		for s in [-1.0,1.0]:
			var p: Vector3 = u*half*s
			var x: Vector3 = v*(half-Vector3.ONE*r)*s
			var y := w*(half-Vector3.ONE*r)
			face(p-x-y,p+x-y,p+x+y,p-x+y,color,finish)
			if r == 0: continue
			for t in [-1.0,1.0]:
				var a: Vector3 = p+x*t
				var b: Vector3 = a + (v*t-u)*s*r
				face(a-y*t,b-y*t,b+y*t,a+y*t,color,finish)
	if r > 0:
		for i in 8:
			var sign3 := Vector3(1 if i&1 else -1,1 if i&2 else -1,1 if i&4 else -1)
			var p := sign3*(half-Vector3.ONE*r)
			builder.set_normal(frame.basis*sign3.normalized())
			var axes := [0,2,1] if sign3.x*sign3.y*sign3.z > 0 else [0,1,2]
			for axis in axes:
				var corner := p
				corner[axis] += sign3[axis]*r
				builder.add_vertex(frame*corner)
	frame = prev

func drum(center: Vector3, radius: float, height: float, color: Color, count := 12, taper := 1.0, finish := Finish.MATTE) -> void:
	var top := center+Vector3.UP*height*.5
	var bottom := top-Vector3.UP*height
	for i in count:
		var a := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/count)*radius
		var b := Vector3.RIGHT.rotated(Vector3.UP,TAU*(i+1)/count)*radius
		face(bottom+a*taper,bottom+b*taper,top+b,top+a,color,finish)
		builder.set_normal(frame.basis.y)
		for p in [top,top+b,top+a]:
			builder.add_vertex(frame*p)


