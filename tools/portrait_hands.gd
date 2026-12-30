extends RefCounted
## Sculpt the strips emitted by build_portrait_meshes.add_finger on outfit
## copies only. Keep the original UVs, triangle order and three curl joints.
const SIDES := 8
const RINGS := 10
const STRIP := SIDES*RINGS

static func sculpt(data: Array) -> void:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var first := points.size()-8*STRIP
	for finger in 8:
		var start := first+finger*STRIP
		var digit := finger%4
		var uv: Vector2 = data[Mesh.ARRAY_TEX_UV][start]
		assert(uv.distance_to(Vector2(0.88,0.18+digit*0.017)) < 0.001)
		shape_digit(data,start,digit,signf(points[start].x))
	for i in first:
		var p: Vector3 = data[Mesh.ARRAY_VERTEX][i]
		if absf(p.x) < 1.33:
			continue
		# Round the end of the original thumb and bring it nearer the palm.
		var blend := smoothstep(0.215,0.34,p.z)
		if blend > 0.0:
			var center := Vector3(signf(p.x)*1.475,2.192,0.31)
			var radii := Vector3(0.063,0.059,0.064)
			var unit := ((p-center)/radii).normalized()
			var tip := center+unit*radii
			tip.z -= 0.026
			data[Mesh.ARRAY_VERTEX][i] = p.lerp(tip,blend)
			data[Mesh.ARRAY_NORMAL][i] = data[Mesh.ARRAY_NORMAL][i].lerp(unit,blend*0.85).normalized()
		elif absf(p.x)>1.47:
			var palm := smoothstep(1.47,1.62,absf(p.x))
			p.x -= signf(p.x)*0.028*palm
			p.y = lerpf(p.y,2.249,palm*0.19)
			data[Mesh.ARRAY_VERTEX][i] = p

static func shape_digit(data: Array, start: int, digit: int, side: float) -> void:
	var length: float = [0.181,0.219,0.239,0.213][digit]
	var radius: float = [0.036,0.042,0.044,0.042][digit]
	var bend: float = [0.091,0.078,0.065,0.043][digit]
	var base_z: float = [-0.071,0.003,0.081,0.158][digit]
	var spread: float = [-0.025,-0.008,0.002,0.021][digit]
	for ring in RINGS:
		var angle := maxi(0,ring-6)*PI/6.0
		var t := minf(1.0,ring/6.0)
		var root := 1.0-smoothstep(0.0,0.38,t)
		var x := 1.53+(length-radius)*t-0.047*root
		var center := Vector3(side*x,2.247-0.015*t-bend*t*t+0.014*root,lerpf(base_z+spread*t,0.04,0.38*root))
		var axis := Vector3(side*(length-radius),-0.015-2*bend*t,spread).normalized()
		var up := Vector3.UP.slide(axis).normalized()
		var across := axis.cross(up)*side
		var width: float = radius*[0.62,1.02,1.08,1.04,0.99,0.94,0.96,0.96,0.96,0.96][ring]
		var curl := smoothstep(1.55,1.646,x)+smoothstep(1.66,1.76,x+radius*sin(angle))
		for j in SIDES:
			var a := TAU*j/SIDES
			var i := start+ring*SIDES+j
			var radial := up*cos(a)+across*sin(a)
			var normal := (radial*cos(angle)+axis*sin(angle)).normalized()
			var point := center+normal*width
			point += up*0.012*cos(a)*cos(angle)*(1.0-t)
			data[Mesh.ARRAY_VERTEX][i] = point
			var palm_normal := Vector3(side*0.34,cos(a),base_z*3.0).normalized()
			data[Mesh.ARRAY_NORMAL][i] = normal.lerp(palm_normal,0.62*(1.0-smoothstep(0.0,0.54,t))).normalized()
			var tangent := axis.slide(normal).normalized() if ring < RINGS-1 else across
			for k in 3:
				data[Mesh.ARRAY_TANGENT][4*i+k] = tangent[k]
			data[Mesh.ARRAY_WEIGHTS][4*i] = maxf(1.0-curl,0.0)
			data[Mesh.ARRAY_WEIGHTS][4*i+1] = 1.0-absf(curl-1.0)
			data[Mesh.ARRAY_WEIGHTS][4*i+2] = maxf(curl-1.0,0.0)
			# Red stores soft crevice shading between adjacent fingers.
			var occlusion := absf(sin(a))*cos(angle)*(1.0-0.65*t)
			data[Mesh.ARRAY_COLOR][i] = Color(1.0-0.29*occlusion,1,1,1)
