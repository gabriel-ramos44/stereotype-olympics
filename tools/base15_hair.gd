extends RefCounted
## Y-up guides, relative to the skull in the Base15 bind pose. +Z is forward.
const CENTER := Vector3(0,3.31,0)
const SEGMENTS := 64
const RINGS := 14
const SIDES := 6
var skull: TriangleMesh
var mesh := SurfaceTool.new()
var count := 0
var phase := 0.0

func build(body: ArrayMesh, head: int, tint := Color.WHITE) -> ArrayMesh:
	count = 0
	phase = 0.0
	mesh.clear()
	skull = body.generate_triangle_mesh()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_bones(PackedInt32Array([head,0,0,0]))
	mesh.set_weights(PackedFloat32Array([1,0,0,0]))
	cap()
	for sign_x: float in [-1.0,1.0]:
		sides(sign_x)
	crown()
	var result := mesh.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/characters/base15_hair.gdshader")
	mat.set_shader_parameter("tint",tint)
	mat.set_shader_parameter("fiber_map",preload("res://assets/characters/portraits/fibers.res"))
	result.surface_set_material(0,mat)
	print("Base15 hair triangles: ",result.surface_get_array_index_len(0)/3)
	return result

func scalp(ray: Vector3) -> Vector3:
	var d := ray.normalized()
	var hit := skull.intersect_segment(CENTER+d*0.96,CENTER)
	assert(not hit.is_empty())
	# The ears sit outside the scalp. Bridge them instead of fitting their rims.
	var radius: float = hit.position.distance_to(CENTER)
	if absf(d.x)>0.85 and d.y<0.0:
		radius = minf(radius,0.543)
	return d*radius

func vertex(p: Vector3, n: Vector3, flow: Vector3, u: float, t: float, value: float) -> void:
	mesh.set_normal(n)
	mesh.set_tangent(Plane(flow.slide(n).normalized(),1.0))
	mesh.set_color(Color(value,value,value,phase))
	mesh.set_uv(Vector2(u,t))
	mesh.add_vertex(CENTER+p)
	count += 1

func panel(a: int, b: int, stride: int) -> void:
	for id in [a,b,a+stride,b,b+stride,a+stride]:
		mesh.add_index(id)

func front_line(phi: float, angle: float) -> float:
	return 0.155+0.057*sin(2.1*angle)-0.036*exp(-pow((wrapf(phi,-PI,PI)+0.29)/0.22,2))

func cap() -> void:
	# Temple points, arches above the ears and a rounded, low neckline.
	for j in RINGS+1:
		var t := float(j)/RINGS
		for i in SEGMENTS:
			var phi := TAU*i/SEGMENTS
			var angle := absf(wrapf(phi,-PI,PI))
			var line := front_line(phi,angle)
			line -= 0.18*smoothstep(0.76,1.15,angle)
			line -= 0.233*exp(-pow((angle-1.34)/0.13,2))
			line -= 0.078*smoothstep(1.46,1.77,angle)
			line -= 0.215*smoothstep(1.83,2.48,angle)
			var theta := acos(clampf(line/0.53,-1,1))*t
			var d := Vector3(sin(phi)*sin(theta),cos(theta),cos(phi)*sin(theta))
			var height := 0.036+0.024*d.y-0.049*pow(t,30)
			var p := scalp(d)+d*height
			var n := (d+Vector3.DOWN*0.33*pow(t,10)).normalized()
			var flow := Vector3(0,0,-1) if d.z > -0.7 else Vector3.DOWN
			vertex(p,n,flow,0,t,0.775+0.066*d.y)
			if j > 0:
				var a := (j-1)*SEGMENTS+i
				var b := (j-1)*SEGMENTS+(i+1)%SEGMENTS
				if j == 1:
					for id in [b,b+SEGMENTS,a+SEGMENTS]:
						mesh.add_index(id)
				else:
					panel(a,b,SEGMENTS)

func sides(_side: float) -> void:
	pass

func crown() -> void:
	pass

# A rounded strip with its shoulders sunk into the cap. Keep the same cross-section
# coordinate along each strand, including the turns over the crown.
func lock(p: Vector3,a: Vector3,b: Vector3,q: Vector3,width: float,depth: float,tone: float,steps := 13, roll := false) -> void:
	phase = fposmod(phase+0.618034,1.0)
	var start := count
	var points := PackedVector3Array()
	var stride := SIDES+1
	for j in steps+1:
		var t := float(j)/steps
		var d := p.bezier_interpolate(a,b,q,t).normalized()
		var axis := p.bezier_derivative(a,b,q,t).slide(d).normalized()
		var across := axis.cross(d)
		var span := pow(maxf(0.0005,sin(PI*pow(t,0.78))),0.6)
		var lift := pow(span,0.75)*(1.0+0.055*sin(TAU*t+TAU*phase))
		if roll:
			lift *= smoothstep(0.0,0.27,t)
			span *= 0.23+0.77*smoothstep(0.0,0.46,t)
		for k in stride:
			var u := 2.0*k/SIDES-1.0
			var ray := (d*0.53+across*width*u*span).normalized()
			var ridge := 0.0
			if roll:
				ridge = 0.017*lift*sin(PI*t)*exp(-pow((u+0.32)/0.22,2))
			var height := ridge-0.017+lift*(depth+0.017)*(1.0-0.56*u*u-0.44*pow(u,6))
			points.append(scalp(ray)+ray*height)
	for j in steps+1:
		var t := float(j)/steps
		for k in stride:
			var idx := j*stride+k
			var point := points[idx]
			var flow := points[mini(idx+stride,points.size()-stride+k)]-points[maxi(k,idx-stride)]
			var lateral := points[idx+int(k<SIDES)]-points[idx-int(k>0)]
			var normal := lateral.cross(flow).normalized()
			var u := 2.0*k/SIDES-1.0
			normal = normal.lerp(point.normalized(),0.49+0.22*absf(u)).normalized()
			# Preserve the longitudinal tangent through the steep turn of the quiff.
			normal = normal.slide(flow.normalized()).normalized()
			vertex(point,normal,flow,u,t,tone*(0.78+0.22*pow(sin(PI*t),0.45))*(1.0-0.115*u*u))
			if j>0 and k>0:
				panel(start+idx-stride,start+idx-stride-1,stride)
