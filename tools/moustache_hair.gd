extends RefCounted
## Two tapered lobes between the nose and the mouth. They drop beside the lips
## and end inside the beard, so every mouth drawing stays visible.
const STEPS := 18
const SIDES := 10
## Path of the left lobe on the face, as x and height.
var path := PackedVector2Array([Vector2(0.004,2.926),Vector2(0.085,2.945),Vector2(0.185,2.905),Vector2(0.232,2.750)])
var thickness := 0.043
var depth := 0.050

func build(body: ArrayMesh, head: int, _tint: Color) -> ArrayMesh:
	var skull := body.generate_triangle_mesh()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_bones(PackedInt32Array([head,0,0,0]))
	st.set_weights(PackedFloat32Array([1,0,0,0]))
	for side: float in [1.0,-1.0]:
		var rings: Array[PackedVector3Array] = []
		for i in STEPS+1:
			var t := i/float(STEPS)
			var at := path[0].bezier_interpolate(path[1],path[2],path[3],t)
			var along := path[0].bezier_derivative(path[1],path[2],path[3],t).normalized()
			var across := Vector2(-along.y,along.x)
			var size := swell(t)
			var ring := PackedVector3Array()
			for k in SIDES:
				var a := TAU*k/SIDES
				var flat := at+across*thickness*size*cos(a)
				# Shallow grooves read as combed hair.
				var lift := depth*size*sin(a)*(1.0+0.13*cos(a*4.0))
				ring.append(Vector3(flat.x*side,flat.y,front(skull,flat)+lift-0.004))
			rings.append(ring)
		for i in STEPS:
			for k in SIDES:
				var n := (k+1)%SIDES
				quad(st,rings[i][k],rings[i][n],rings[i+1][k],rings[i+1][n],side)
		for k in range(1,SIDES-1):
			triangle(st,rings[0][0],rings[0][k+1],rings[0][k],side)
			triangle(st,rings[STEPS][0],rings[STEPS][k],rings[STEPS][k+1],side)
	st.index()
	st.generate_normals()
	return st.commit()

func swell(t: float) -> float:
	return lerpf(0.62,1.0,smoothstep(0.0,0.30,t))*(1.0-0.45*smoothstep(0.45,1.0,t))

func front(skull: TriangleMesh, at: Vector2) -> float:
	var hit := skull.intersect_segment(Vector3(at.x,at.y,1.0),Vector3(at.x,at.y,0.0))
	assert(not hit.is_empty(),"The moustache left the face")
	return hit.position.z

func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, side: float) -> void:
	triangle(st,a,c,b,side)
	triangle(st,b,c,d,side)

func triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, side: float) -> void:
	for p in ([a,b,c] if side>0.0 else [a,c,b]):
		st.add_vertex(p)
