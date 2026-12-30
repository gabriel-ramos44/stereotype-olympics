extends "res://tools/characters/long.gd"

func _init() -> void:
	neck_cut = 2.455
	wrist_floor = 1.03
	waist_cut = 1.305
	shoe_cut = 0.291

func dress(outfit: Outfit) -> void:
	# The donor thumbs extend inward beyond the normal sleeve clipping region.
	var kept := PackedInt32Array()
	for i in range(0,triangles.size(),3):
		var p := Vector3.ZERO
		for k in 3:
			p += source_points[triangles[i+k]]/3.0
		if p.y>1.04 and p.y<1.49 and (absf(p.x)>0.54 or (absf(p.x)>0.492 and p.z>0.224)):
			continue
		kept.append_array(triangles.slice(i,i+3))
	triangles = kept
	# Leave the Base15 neck intact but tuck its front under the closed shirt.
	var vertices: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var p := vertices[i]
		if p.z>0 and p.y>2.10 and p.y<2.57:
			p.z *= 0.72+0.28*smoothstep(2.37,2.50,p.y)
			vertices[i] = p
	body[Mesh.ARRAY_VERTEX] = vertices
	super.dress(outfit)
	add_neckwear(outfit)

func add_neckwear(outfit: Outfit) -> void:
	outfit.accessories.append(neckwear(false))
	outfit.accessories.append(neckwear(true))

func cuff_distance(p: Vector3) -> float:
	return p.y-1.536-0.29*(absf(p.x)-0.79)

func fit(p: Vector3) -> Vector3:
	var x := absf(p.x)
	var arm := smoothstep(0.495,0.62,x)*smoothstep(1.14,1.43,p.y)
	var wrist := arm*(1.0-smoothstep(1.56,2.14,p.y))
	var shoulder := smoothstep(1.88,2.3,p.y)
	var calf := 1.0-smoothstep(0.42,1.24,p.y)
	p.x *= 1.0+0.045*arm+0.045*shoulder
	p.x += signf(p.x)*calf*0.019
	p.z = (p.z-0.065)*(1.0+0.09*shoulder)+0.04
	p.z -= 0.035*calf
	p.y += 0.067*wrist+0.079*shoulder
	var collar := smoothstep(2.39,2.53,p.y)*(1.0-smoothstep(0.20,0.38,x))
	p.x *= 1.0-0.32*collar
	p.z *= 1.0-0.32*collar
	p.y -= 0.054*collar
	p.z += 0.018*shoulder*smoothstep(0.08,0.22,p.z)
	return p

# Sections run from the top fold to the tip. Wrap a rounded rectangular
# cross-section around each guide to give the edges real thickness.
func neckwear(knot: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sections := [
		[0.169,2.536,0.124,0.074,0.026],
		[0.140,2.507,0.206,0.108,0.027],
		[0.158,2.461,0.245,0.092,0.045],
		[0.167,2.406,0.269,0.074,0.041],
		[0.146,2.352,0.318,0.046,0.023],
		[0.129,2.29,0.353,0.006,0.007]
	]
	if knot:
		sections = [
			[0,2.505,0.249,0.051,0.029],
			[0,2.47,0.293,0.084,0.048],
			[0,2.441,0.323,0.087,0.054],
			[0,2.369,0.352,0.069,0.045],
			[0,2.346,0.354,0.055,0.032],
			[0,2.337,0.337,0.048,0.01]
		]
	for side in ([1] if knot else [-1,1]):
		var prev := PackedVector3Array()
		for row in sections.size():
			var ring := PackedVector3Array()
			var g: Array = sections[row]
			for j in 16:
				var a := TAU*j/16.0
				var u := signf(cos(a))*pow(absf(cos(a)),0.59)
				var v := signf(sin(a))*pow(absf(sin(a)),0.64)
				var dx: float = g[3]*u
				var z: float = g[2]+g[4]*v
				if not knot:
					z -= dx*0.83
					z += minf(v,0.0)*g[4]*1.4
				var lift := 0.0 if knot else dx*0.24
				ring.append(Vector3(side*(g[0]+dx),g[1]+lift,z))
			for j in 16:
				var k := (j+1)%16
				var poly := []
				if row>0:
					poly = [prev[j],ring[j],prev[k],prev[k],ring[j],ring[k]]
				if row==0:
					poly.append_array([Vector3(side*g[0],g[1],g[2]),ring[j],ring[k]])
				elif row==sections.size()-1:
					poly.append_array([Vector3(side*g[0],g[1],g[2]),ring[k],ring[j]])
				if side<0:
					poly.reverse()
				for point in poly:
					st.add_vertex(point)
			prev = ring
	st.index()
	st.generate_normals()
	var data := st.commit_to_arrays()
	weights.bind(data,Part.FIELD_SUIT)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

