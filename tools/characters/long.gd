extends "res://tools/characters/fit.gd"

var neck_cut := 2.575
var wrist_floor := 1.18
var waist_cut := 1.53
var shoe_cut := 0.415

func dress(outfit: Outfit) -> void:
	var pieces := [SurfaceTool.new(),SurfaceTool.new(),SurfaceTool.new()]
	for piece in pieces:
		piece.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,triangles.size(),3):
		var center := Vector3.ZERO
		var longest := 0.0
		for k in 3:
			longest = maxf(longest,source_points[triangles[i+k]].distance_to(source_points[triangles[i+(k+1)%3]]))
			center += source_points[triangles[i+k]]/3.0
		var x := absf(center.x)
		var y := center.y
		if y>neck_cut or longest>0.26:
			continue
		var part := 0 if y>waist_cut or (y>wrist_floor and x>0.58) else (1 if y>shoe_cut else 2)
		var surface: SurfaceTool = pieces[part]
		if y<wrist_floor or x<0.565:
			for k in 3:
				surface.add_vertex(fit(source_points[triangles[i+k]]).snapped(Vector3.ONE*0.00001))
			continue
		var poly: Array[Vector3] = []
		var cut: Array[Vector3] = []
		for k in 3:
			var a := source_points[triangles[i+k]]
			var b := source_points[triangles[i+(k+1)%3]]
			var da := cuff_distance(a)
			var db := cuff_distance(b)
			if da >= 0:
				poly.append(a)
			if (da < 0) != (db < 0):
				var edge := a.lerp(b,da/(da-db))
				poly.append(edge)
				cut.append(edge)
		if cut.size() == 2:
			var mid := (cut[0]+cut[1])*0.5
			if mid.y > 1.4:
				# Reverse the shared edge so the return has consistent winding.
				var first := poly.find(cut[0])
				var forward := poly[(first+1)%poly.size()] == cut[1]
				var a := fit(cut[1] if forward else cut[0])
				var b := fit(cut[0] if forward else cut[1])
				var c := cuff_inner(a)
				var d := cuff_inner(b)
				for v in [a,b,c,c,b,d]:
					surface.add_vertex(v.snapped(Vector3.ONE*0.00001))
		for k in range(2,poly.size()):
			for p in [poly[0],poly[k-1],poly[k]]:
				surface.add_vertex(fit(p).snapped(Vector3.ONE*0.00001))
	add_collar(pieces[0])
	for i in 3:
		var piece: SurfaceTool = pieces[i]
		piece.index()
		piece.generate_normals()
		var arrays := piece.commit_to_arrays()
		weights.bind(arrays,Part.FIELD_SUIT)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		outfit.set(["shirt","shorts","footwear"][i],mesh)
	outfit.exposed_body = uncovered()

func after_hair(outfit: Outfit) -> void:
	outfit.exposed_body = hide_crown()

# Rolled collar from lapel to lapel. The inner edge returns under the neck.
func add_collar(surface: SurfaceTool) -> void:
	var profile := [Vector2(0.221,2.353),Vector2(0.31,2.382),Vector2(0.326,2.411),Vector2(0.322,2.464),
		Vector2(0.292,2.507),Vector2(0.274,2.518),Vector2(0.245,2.515),
		Vector2(0.181,2.455)]
	var previous := PackedVector3Array()
	for i in 49:
		var angle := lerpf(-2.37,2.37,i/48.0)
		var end := smoothstep(1.58,2.37,absf(angle))
		var row := PackedVector3Array()
		for point: Vector2 in profile:
			var radius := point.x+0.024*absf(sin(angle))-0.045*end
			row.append(Vector3(radius*sin(angle),point.y+0.018+0.029*absf(sin(angle))-0.131*end,0.023-0.91*radius*cos(angle)))
		if i>0:
			for j in range(1,row.size()):
				for v in [previous[j-1],row[j-1],previous[j],previous[j],row[j-1],row[j]]:
					surface.add_vertex(v)
		previous = row

func hide_crown() -> ArrayMesh:
	var indices: PackedInt32Array = body[Mesh.ARRAY_INDEX]
	var visible := PackedInt32Array()
	for i in range(0,indices.size(),3):
		var covered := true
		for j in 3:
			var p: Vector3 = body[Mesh.ARRAY_VERTEX][indices[i+j]]
			if p.y<3.59 or p.z>0.29:
				covered = false
				break
		if not covered:
			visible.append_array(indices.slice(i,i+3))
	assert(visible.size()<indices.size())
	body[Mesh.ARRAY_INDEX] = visible
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,body)
	return result

func cuff_distance(p: Vector3) -> float:
	return p.y-1.766-0.39*(absf(p.x)-0.81)+0.065*(p.z-0.14)

func cuff_inner(p: Vector3) -> Vector3:
	return p.lerp(Vector3(signf(p.x)*0.83,1.57,0.14),0.48)

# Match the Base15 cross sections in bind space. Keep the same deformation
# on both sides of each material boundary, including the boot opening.
func fit(p: Vector3) -> Vector3:
	var x := absf(p.x)
	var sleeve := smoothstep(1.13,1.50,p.y)*smoothstep(0.45,0.63,x)*(1.0-smoothstep(2.08,2.38,p.y))
	var leg := 1.0-smoothstep(0.3,1.43,p.y)
	if p.y<0.22:
		p.y = lerpf(0.0,p.y,smoothstep(0.045,0.22,p.y))
	p.x *= 0.94-0.09*leg+0.07*sleeve
	p.z = (p.z-0.046)*0.94+0.045+0.036*sleeve
	p.y -= 0.055*smoothstep(0.44,1.48,p.y)+0.105*sleeve

	var boot := 1.0-smoothstep(0.33,0.78,p.y)
	var calf := 1.0-smoothstep(0.78,1.21,p.y)
	p.x += signf(p.x)*(0.031*calf+0.014*boot)
	p.z = lerpf(p.z,(p.z-0.16)*0.95+0.137,boot)
	p.z -= 0.055*smoothstep(0.14,0.40,p.y)*(1.0-smoothstep(0.9,1.45,p.y))
	var torso := smoothstep(1.17,1.48,p.y)*(1.0-sleeve)
	var chest := smoothstep(1.72,2.19,p.y)
	var neck := smoothstep(2.27,2.48,p.y)*(1.0-smoothstep(0.16,0.36,x))
	p.x *= 1.0+torso*(0.085+0.045*chest)*(1.0-neck)
	p.z += (p.z-0.055)*torso*(0.12+0.085*chest)*(1.0-neck)
	p.y += 0.039*chest*(1.0-neck)
	# Turn the open neckline into the neck, hiding the source cut.
	var fold := smoothstep(2.435,2.51,p.y)*(1.0-smoothstep(0.18,0.30,x))
	var rear := (1.0-smoothstep(0.0,0.16,p.z))*(1.0-smoothstep(0.29,0.49,x))
	p.y -= maxf(0.0,p.y-2.46)*rear
	p.x *= 1.0-0.41*fold
	p.z *= 1.0-0.44*fold
	p.y -= 0.085*fold*(1.0-smoothstep(0.04,0.21,p.z))
	var wrist := sleeve*(1.0-smoothstep(1.58,1.88,p.y))
	p.x = lerpf(p.x,signf(p.x)*0.83,wrist*0.11)
	p.z += 0.038*wrist
	# A folded cuff needs clearance for a rotating wrist.
	var depth := cuff_depth(p)
	var band := wrist*(1.0-smoothstep(0.065,0.11,depth))
	var axis := Vector3(signf(p.x)*(0.82-0.43*(p.y-1.61)),p.y,0.135-0.37*(p.y-1.61))
	p += (p-axis)*0.16*band
	# Ease the trousers into a narrow band above the boot.
	var hem := 1.0-smoothstep(0.035,0.105,absf(p.y-0.45))
	p.x = lerpf(p.x,signf(p.x)*0.37,0.09*hem)
	p.z *= 1.0-0.09*hem
	p.z -= 0.035*boot*smoothstep(0.12,0.47,p.z)
	return p

static func cuff_depth(p: Vector3) -> float:
	return p.y-1.606-0.39*(absf(p.x)-0.82)+0.065*(p.z-0.14)

func fit_wrist(v: Vector3) -> Vector3:
	if v.y>=1.95:
		return v
	var axis := Vector3(signf(v.x)*(0.825-0.42*(v.y-1.54)),v.y,0.168-0.38*(v.y-1.54))
	# Spread the taper along the arm rather than pinching the thumb web.
	var wrist := v.y-0.23*(absf(v.x)-0.80)-0.10*(v.z-0.17)
	var base := (1.0-smoothstep(0.615,0.765,absf(v.x)))*smoothstep(0.08,0.26,v.z)
	base *= 1.0-smoothstep(1.53,1.67,v.y)
	var fitted := v.lerp(axis,0.52*smoothstep(1.365,1.66,wrist))
	fitted.x += signf(v.x)*0.016*base*smoothstep(1.37,1.49,v.y)
	fitted.z -= 0.021*base
	return fitted

func uncovered() -> ArrayMesh:
	# Tuck only the concealed forearm and base of neck in the outfit copy.
	const Geometry = preload("res://tools/base15_geometry.gd")
	var pinned := anatomy.pins(Mask.HAND | Mask.FOREARM)
	for i in pinned.size():
		pinned[i] = 1-pinned[i]
	Geometry.deform(body,fit_wrist,pinned)
	var positions: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for i in positions.size():
		var v := positions[i]
		var x := absf(v.x)
		if v.y>2.10 and v.y<2.60:
			var tuck := 1.0-smoothstep(2.44,2.57,v.y)
			var inset := 0.26 if v.z<0.0 else 0.03+0.22*(1.0-smoothstep(2.22,2.38,v.y))
			var shoulder := smoothstep(0.195,0.36,x)
			positions[i].y -= 0.155*shoulder*tuck
			positions[i] *= Vector3(1.0-(0.21+0.25*shoulder)*tuck,1,1.0-inset*tuck)
	body[Mesh.ARRAY_VERTEX] = positions
	body[Mesh.ARRAY_INDEX] = anatomy.exposed(body,Mask.HAND | Mask.NECK | Mask.HEAD,visible_skin)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,body)
	return mesh

func visible_skin(p: Vector3) -> bool:
	# Keep a return inside each cuff and a continuous ring under the collar.
	var wrist := absf(p.x)>0.555 and p.y<1.654+0.39*maxf(absf(p.x)-0.82,-0.06)-0.065*(p.z-0.14) and p.y>1.06
	return wrist or (p.y>2.16 and absf(p.x)<0.258)
