extends RefCounted
## Fit rolled fabric bands onto the bind pose. All geometry shares the body surface.
const PROFILE := [0.0,0.09,0.23,0.76,0.94,1.0]
const HEIGHT := [-0.012,0.013,0.022,0.025,0.017,-0.014]
var data: Array
var source: Array
var tris: Array[Vector3i] = []

static func save_detail(name: String, path: String) -> Error:
	var bytes := FileAccess.get_file_as_bytes("res://.godot/"+name+".rgba")
	if bytes.size() != 1024*1024*4:
		push_error("Run sculpt_kurta.py in Blender before baking the outfits.")
		return ERR_INVALID_DATA
	var detail := Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,bytes)
	detail.generate_mipmaps()
	return ResourceSaver.save(ImageTexture.create_from_image(detail),path,ResourceSaver.FLAG_COMPRESS)

func fit(arrays: Array, cut: String) -> void:
	var center_x := 393.0 if cut == "kurta" else (376.0 if cut == "suit" else 375.0)
	data = arrays
	preload("res://tools/portrait_hands.gd").sculpt(data)
	# Lay out the front in bind space so buttons stay round at the sternum.
	# Blend back to the original islands before the shoulder and side seams.
	var coords: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var bind_coords := PackedVector2Array()
	for i in coords.size():
		var p: Vector3 = data[Mesh.ARRAY_VERTEX][i]
		bind_coords.append(Vector2(absf(p.x),p.y))
		var uv := coords[i]*1254.0
		if uv.y < 890 or absf(uv.x-393.0)>161 or p.y < 1.38 or p.y > 2.56:
			continue
		var blend := smoothstep(0.025,0.13,p.z)*smoothstep(1.38,1.50,p.y)
		blend *= 1.0-smoothstep(0.315 if cut == "suit" else 0.255,0.465,absf(p.x))
		var front := Vector2(center_x+p.x*286.0,893.0+(2.53-p.y)*309.0)
		if cut in ["shirt","blouse"]:
			# The neckline in these atlases ends at row 947. Anchor the
			# collar at the neck and preserve the waistband at the other end.
			front.y += 44.0 * smoothstep(1.50,2.48,p.y)
		elif cut == "bush":
			# Leave room for the open neckline below the chin in the riding pose.
			front.y += 8.0 * smoothstep(1.58,2.48,p.y)
		coords[i] = uv.lerp(front,blend)/1254.0
	data[Mesh.ARRAY_TEX_UV] = coords
	if data[Mesh.ARRAY_TEX_UV2] == null:
		data[Mesh.ARRAY_TEX_UV2] = bind_coords
	source = arrays.duplicate(true)
	var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	for i in range(0,indices.size(),3):
		var p: Vector3 = source[Mesh.ARRAY_VERTEX][indices[i]]
		if p.y > 0.20 and p.y < 2.68:
			tris.append(Vector3i(indices[i],indices[i+1],indices[i+2]))
	for s in [-1.0,1.0]:
		var cuff := 0.715 if cut == "beach" else 1.24
		ring(Vector3(cuff*s,2.36-0.065*cuff,0.036), Vector3.RIGHT*s, 0.082, 16,cut in ["beach","suit"])
		if cut == "beach":
			ring(Vector3(0.26*s,0.898,0.0),Vector3.UP,0.072,18)
		else:
			trouser_hem(s,cut == "kurta")
	front_panels(cut)
	if cut == "beach":
		ring(Vector3(0,1.516,0),Vector3.UP,0.045,36,true)
	elif cut == "kurta":
		# The embroidered front already has its own split hem.
		ring(Vector3(0,1.472,0),Vector3.UP,0.070,36,true,true)
	if cut != "suit":
		shape_shirt(cut == "beach", cut == "blouse")
	# Recess the painted foot inside the new footwear, retaining the ankle.
	for i in source[Mesh.ARRAY_VERTEX].size():
		var p: Vector3 = source[Mesh.ARRAY_VERTEX][i]
		if p.y < 0.28:
			var ankle := Vector3(signf(p.x)*0.295,0.17,-0.135)
			var recess := smoothstep(0.19,0.28,p.y)
			if cut == "beach":
				recess = smoothstep(0.17,0.255,p.y)
			data[Mesh.ARRAY_VERTEX][i] = p.lerp(ankle,0.87*(1.0-recess))

# Deform the finished shirt and its trim together, after projecting the atlas.
func shirt_position(p: Vector3, beach: bool, blouse: bool) -> Vector3:
	var x := absf(p.x)
	var torso := smoothstep(1.44,1.54,p.y)*(1.0-smoothstep(2.27,2.51,p.y))
	var arm := smoothstep(0.36,0.55,x)*smoothstep(1.97,2.17,p.y)
	var hem := 1.0-smoothstep(1.56,1.85,p.y)
	var ease := (0.14 if beach else 0.105) + hem*(0.085 if beach else 0.055)
	var fullness := torso*(1.0-arm)*ease
	var radial := Vector2(p.y-2.36+0.065*x,p.z-0.036).normalized()
	var shoulder := smoothstep(0.22,0.45,x)*(1.0-smoothstep(0.48,0.69,x))
	var sleeve := 0.0
	if beach:
		sleeve = (0.035+0.024*smoothstep(0.55,0.71,x))*(1.0-smoothstep(0.74,0.82,x))
	else:
		var elbow := 1.0-smoothstep(0.0,0.26,absf(x-0.88))
		sleeve = (0.046+elbow*0.017*sin(35*x+8*p.z))*(1.0-smoothstep(1.13,1.26,x))
	var crown := 1.0-smoothstep(2.46,2.57,p.y)
	if blouse:
		# Taper the blouse above its flared hem. Leave neck and cuffs fixed.
		var waist := smoothstep(1.47,1.84,p.y)*(1.0-smoothstep(1.84,2.22,p.y))
		fullness += (1.0-arm)*torso*(0.065*hem - 0.185*waist - 0.045)
		sleeve *= 0.45
		p.x -= signf(p.x)*0.046*shoulder*smoothstep(1.98,2.36,p.y)*crown
		shoulder *= 0.25
	var lift := arm*sleeve*crown
	return p+Vector3(p.x*fullness, radial.x*lift+0.020*shoulder*crown*smoothstep(2.30,2.46,p.y),
		p.z*fullness+radial.y*lift)

func shape_shirt(beach: bool, blouse: bool) -> void:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = data[Mesh.ARRAY_TANGENT]
	for i in points.size():
		var p := points[i]
		var bind: Vector2 = data[Mesh.ARRAY_TEX_UV2][i]
		if bind.y < 1.4 or bind.y > 2.57 or bind.x > (0.83 if beach else 1.3):
			continue
		# Transport the original shading frame across UV seams and folded edges.
		var gradient := Basis.IDENTITY
		for axis in 3:
			var d := Basis.IDENTITY[axis]*0.001
			gradient[axis] = (shirt_position(p+d,beach,blouse)-shirt_position(p-d,beach,blouse))*500.0
		var n := (gradient.inverse().transposed()*normals[i]).normalized()
		var t := gradient*Vector3(tangents[4*i],tangents[4*i+1],tangents[4*i+2])
		t = t.slide(n).normalized()
		points[i] = shirt_position(p,beach,blouse)
		normals[i] = n
		for axis in 3:
			tangents[4*i+axis] = t[axis]
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TANGENT] = tangents

func trouser_hem(side: float, gathered: bool) -> void:
	# Cross-section from the underside of the hem up into the calf.
	var heights := [0.26,0.25,0.26,0.29,0.32,0.35,0.38,0.42,0.46,0.50,0.55,0.61]
	var radii := [0.066,0.144,0.161,0.165,0.163,0.162,0.159,0.172,0.174,0.17,0.16,0.14]
	if gathered:
		heights = [0.28,0.27,0.28,0.31,0.33,0.34,0.36,0.39,0.44,0.49,0.54,0.61]
		radii = [0.065,0.116,0.13,0.131,0.125,0.15,0.171,0.186,0.19,0.18,0.17,0.14]
	var first: int = data[Mesh.ARRAY_VERTEX].size()
	var steps := 24
	var count := heights.size()
	for i in steps+1:
		var angle := TAU*(i%steps)/steps
		var outward := Vector3.BACK.rotated(Vector3.UP,angle)
		for j in count:
			var y: float = heights[j]
			var fold := sin(angle*3.0+side+y*7.0)+0.5*sin(angle*5.0-y*10.0)
			var radius: float = radii[j]+fold*(0.009 if gathered else 0.005)*smoothstep(0.30,0.39,y)
			var center := Vector3(0.295*side,y,-0.135)
			radius *= 1.23
			# Sample above the shoe so leather texels never wrap onto the cloth.
			add_sample(Vector3(center.x,maxf(y,0.34),center.z),outward,0.0,Vector3.UP)
			# Stay on the front fabric island across the wrap. The original
			# ankle seam crosses the shoe island when interpolated around a ring.
			var front_uv: Vector2 = data[Mesh.ARRAY_TEX_UV][first+j]
			data[Mesh.ARRAY_TEX_UV][-1] = front_uv+Vector2(0.012*outward.x,0.026*(y-0.34))
			var point := center+outward*radius
			point.y += (0.012*sin(angle+side)+0.014*outward.z)*(1.0-smoothstep(0.42,0.56,y))
			var blend := smoothstep(0.44,0.61,y)
			data[Mesh.ARRAY_VERTEX][-1] = point.lerp(data[Mesh.ARRAY_VERTEX][-1]-outward*0.014,blend)
			data[Mesh.ARRAY_TEX_UV2][-1] = Vector2(absf(point.x),point.y)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for i in steps+1:
		for j in count:
			var k := first+i*count+j
			var around := points[first+((i+1)%steps)*count+j]-points[first+((i+steps-1)%steps)*count+j]
			var along := points[k+int(j<count-1)]-points[k-int(j>0)]
			var normal := around.cross(along).normalized()
			var tangent := along.slide(normal).normalized()
			data[Mesh.ARRAY_NORMAL][k] = normal
			for axis in 3:
				data[Mesh.ARRAY_TANGENT][k*4+axis] = tangent[axis]
	join_rows(first,steps,count)

func ring(center: Vector3, axis: Vector3, width: float, steps: int, binding := false, back_only := false) -> void:
	var first: int = data[Mesh.ARRAY_VERTEX].size()
	var start := steps/4 if back_only else 0
	var end := steps-start
	for i in range(start,end+1):
		var normal := Vector3.BACK.rotated(axis,TAU*(i%steps)/steps)
		for j in PROFILE.size():
			var origin: Vector3 = center + axis*width*(PROFILE[j]-0.5)
			var tuck := back_only and (i == start or i == end)
			add_sample(origin,normal,-0.016 if tuck else HEIGHT[j]*0.75,axis)
			if binding:
				# Green marks seam binding. Red tracks the width of its piping.
				data[Mesh.ARRAY_COLOR][-1] = Color(PROFILE[j],1,0,1)
	join_rows(first,end-start)

func add_front_panel(rows: Array, depth: float) -> void:
	# Rows are the two edges traced on the original 1254px garment atlas.
	# Project onto the actual deformed triangle to preserve registration and rigging.
	var first: int = data[Mesh.ARRAY_VERTEX].size()
	var uv: PackedVector2Array = source[Mesh.ARRAY_TEX_UV]
	var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	for i in rows.size()-1:
		var steps := maxi(1,ceili(rows[i].distance_to(rows[i+1])/24.0))
		for k in steps+int(i==rows.size()-2):
			var row: Vector4 = rows[i].lerp(rows[i+1],float(k)/steps)
			for j in PROFILE.size():
				var pixel := Vector2(row.x,row.y).lerp(Vector2(row.z,row.w),PROFILE[j])
				var target := pixel/1254.0
				var found := false
				for tri in tris:
					if not Geometry2D.point_is_inside_triangle(target,uv[tri.x],uv[tri.y],uv[tri.z]):
						continue
					var bary := Geometry3D.get_triangle_barycentric_coords(Vector3(target.x,target.y,0),
						Vector3(uv[tri.x].x,uv[tri.x].y,0),Vector3(uv[tri.y].x,uv[tri.y].y,0),Vector3(uv[tri.z].x,uv[tri.z].y,0))
					if not bary.is_finite() or bary[bary.min_axis_index()] < -0.001:
						continue
					var hit := points[tri.x]*bary.x+points[tri.y]*bary.y+points[tri.z]*bary.z
					if hit.z < 0.05:
						continue
					var lift: float = HEIGHT[j]*depth
					if (i==0 and k==0) or k==steps:
						lift = -0.008
					append_sample(tri,bary,hit,Vector3.BACK,lift,Vector3.RIGHT)
					found = true
					break
				assert(found,str(pixel))
	join_rows(first,(data[Mesh.ARRAY_VERTEX].size()-first)/PROFILE.size()-1)

func front_panels(cut: String) -> void:
	if cut == "bush":
		for s in [-1,1]:
			add_front_panel([Vector4(375+s*25,981,375+s*28,981),
				Vector4(375+s*8,952,375+s*48,962),
				Vector4(375+s*31,948,375+s*53,951),
				Vector4(375+s*38,941,375+s*43,942)],1.3)
			var mid: int = 375+s*64
			add_front_panel([Vector4(mid-4,1049,mid+4,1049),
				Vector4(mid-31,1037,mid+31,1037),
				Vector4(mid-31,1005,mid+31,1005)],.82)
	elif cut == "beach":
		# Pocket with a pointed lower edge and two folded collar tips.
		add_front_panel([Vector4(416,1005,477,1005),Vector4(416,1009,477,1009),
			Vector4(416,1063,477,1063),Vector4(446,1078,449,1078)],0.63)
		for s in [-1,1]:
			add_front_panel([Vector4(375+s*37,904,375+s*46,910),
				Vector4(375+s*18,930,375+s*48,932),
				Vector4(375+s*6,949,375+s*38,952),
				Vector4(375+s*27,978,375+s*29,978)],1.95)
	elif cut in ["shirt","blouse"]:
		# Both collars are painted into the shirt front.
		return
	elif cut == "suit":
		add_front_panel([Vector4(373,1102,379,1102),Vector4(356,1032,396,1032),
			Vector4(358,973,394,973),Vector4(364,945,388,945),
			Vector4(352,925,400,925),Vector4(365,905,387,905)],1.2)
		for s in [-1,1]:
			add_front_panel([Vector4(376+s*2,1110,376+s*4,1110),
				Vector4(376+s*29,996,376+s*58,996),
				Vector4(376+s*48,924,376+s*85,934),
				Vector4(376+s*51,916,376+s*70,917),
				Vector4(376+s*54,911,376+s*92,909),
				Vector4(376+s*60,903,376+s*78,903)],1.88)
	else:
		for s in [-1,1]:
			add_front_panel([Vector4(393+s*1,1051,393+s*5,1053),
				Vector4(393+s*11,1014,393+s*31,1016),
				Vector4(393+s*34,957,393+s*58,962),
				Vector4(393+s*41,921,393+s*64,925),
				Vector4(393+s*34,904,393+s*46,904)],1.06)


func add_sample(origin: Vector3, direction: Vector3, height: float, across: Vector3) -> void:
	var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var nearest := INF
	var hit := Vector3.ZERO
	var tri := Vector3i.ZERO
	for f in tris:
		var p = Geometry3D.ray_intersects_triangle(origin,direction,points[f.x],points[f.y],points[f.z])
		if p != null and origin.distance_squared_to(p) < nearest:
			nearest = origin.distance_squared_to(p)
			hit = p
			tri = f
	assert(nearest < 0.4, str(origin))
	var bary := Geometry3D.get_triangle_barycentric_coords(hit,points[tri.x],points[tri.y],points[tri.z])
	append_sample(tri,bary,hit,direction,height,across)

func append_sample(tri: Vector3i, bary: Vector3, hit: Vector3, direction: Vector3, height: float, across: Vector3) -> void:
	var weights := {}
	var uv := Vector2.ZERO
	var normal := Vector3.ZERO
	for j in 3:
		uv += source[Mesh.ARRAY_TEX_UV][tri[j]]*bary[j]
		normal += source[Mesh.ARRAY_NORMAL][tri[j]]*bary[j]
		for k in range(tri[j]*4,tri[j]*4+4):
			var bone: int = source[Mesh.ARRAY_BONES][k]
			weights[bone] = weights.get(bone,0.0)+source[Mesh.ARRAY_WEIGHTS][k]*bary[j]
	var bones := weights.keys()
	bones.sort_custom(func(a,b): return weights[a]>weights[b])
	var total := 0.0
	for i in mini(4,bones.size()):
		total += weights[bones[i]]
	for i in 4:
		data[Mesh.ARRAY_BONES].append(bones[i] if i < bones.size() else 0)
		data[Mesh.ARRAY_WEIGHTS].append(weights[bones[i]]/total if i < bones.size() else 0.0)
	var j: int = (data[Mesh.ARRAY_VERTEX].size()-source[Mesh.ARRAY_VERTEX].size())%PROFILE.size()
	normal = (normal.normalized()+across*[-1.2,-0.65,-0.12,0.08,0.62,1.2][j]).normalized()
	var tangent := across.slide(normal).normalized()
	data[Mesh.ARRAY_VERTEX].append(hit+direction*height)
	data[Mesh.ARRAY_NORMAL].append(normal)
	data[Mesh.ARRAY_TANGENT].append_array([tangent.x,tangent.y,tangent.z,1.0])
	data[Mesh.ARRAY_TEX_UV].append(uv)
	if data[Mesh.ARRAY_TEX_UV2] != null:
		data[Mesh.ARRAY_TEX_UV2].append(Vector2(absf(hit.x),hit.y))
	data[Mesh.ARRAY_COLOR].append(Color.WHITE)

func join_rows(first: int, steps: int, stride := PROFILE.size()) -> void:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for i in steps:
		for j in stride-1:
			var a := first+i*stride+j
			var b := a+stride
			var normal := (points[b]-points[a]).cross(points[a+1]-points[a])
			if normal.dot(data[Mesh.ARRAY_NORMAL][a]) < 0:
				data[Mesh.ARRAY_INDEX].append_array([a,b,a+1,b,b+1,a+1])
			else:
				data[Mesh.ARRAY_INDEX].append_array([a,a+1,b,b,a+1,b+1])

