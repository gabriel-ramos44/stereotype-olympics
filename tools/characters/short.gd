extends "res://tools/characters/fit.gd"
const Geometry = preload("res://tools/base15_geometry.gd")

func dress(outfit: Outfit) -> void:
	outfit.shirt = extract(Part.SHIRT,Color("078da1"))
	outfit.shorts = extract(Part.SHORTS,Color("eac492"))
	outfit.exposed_body = uncovered()

# Positive inside. Both garments use the exact same waist contour.
func distance_to_cut(p: Vector3, part: Part) -> float:
	var x := absf(p.x)
	var y := p.y
	# The shirt tail dips at the buttons and rises over both hips.
	var back := smoothstep(0.0,0.32,0.045-p.z)
	var waist := y-1.334-0.08*x-0.044*smoothstep(0.24,0.46,x)
	waist -= 0.039*back*(1.0-smoothstep(0.18,0.44,x))
	if part == Part.SHORTS:
		return minf(minf(-waist,y-0.945),0.565-x)
	var sleeve := y-1.925-0.52*(x-0.64)
	var torso := 0.564-0.24*(y-1.35)-x
	var collar := 2.46-y
	if p.z > 0.09:
		collar = minf(collar,2.145+1.85*x-y)
	return minf(minf(waist,collar),maxf(sleeve,torso))

func fit(p: Vector3, part: Part) -> Vector3:
	var q := p
	var cuff := 1.0-smoothstep(1.03,1.34,p.y)
	q.x *= 1.135+0.045*cuff
	q.z = (p.z-0.045)*(1.19+0.035*cuff)+0.054
	q.y += 0.085
	# Tuck the waistband under the print. The shirt returns to this same
	# inset edge, so the two meshes still meet when the hips bend.
	if part == Part.SHORTS:
		var tuck := smoothstep(1.22,1.33,p.y)
		q -= Vector3(q.x,0.0,q.z-0.054).normalized()*0.038*tuck
		q.y += 0.014*tuck
	elif p.y < 1.55:
		var hem := 1.0-smoothstep(0.0,0.09,absf(distance_to_cut(p,part)))
		q.y -= 0.012*hem
		q += Vector3(q.x,0.0,q.z-0.054).normalized()*0.012*hem
	return q

# Roll open cuffs inward to meet the limb, even when seen from below.
func inner_edge(p: Vector3) -> Vector3:
	var side := signf(p.x)
	if p.y < 1.2:
		return p.lerp(Vector3(side*0.30,1.12,0.04),0.55)
	if p.y > 2.46 or (p.y > 2.20 and absf(p.x)<0.23):
		return Vector3(p.x*0.82,p.y-0.025,p.z*0.57)
	return p.lerp(Vector3(side*0.69,2.015,0.015),0.62)

func extract(part: Part, color: Color) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Clip each triangle against the contour instead of dropping whole faces.
	for i in range(0,triangles.size(),3):
		var poly: Array[Vector3] = []
		var cut: Array[Vector3] = []
		for k in 3:
			var a := source_points[triangles[i+k]]
			var b := source_points[triangles[i+(k+1)%3]]
			var da := distance_to_cut(a,part)
			var db := distance_to_cut(b,part)
			if da >= 0:
				poly.append(a)
			if (da < 0) != (db < 0):
				var edge := a.lerp(b,da/(da-db))
				poly.append(edge)
				cut.append(edge)
		if cut.size() == 2:
			var mid := (cut[0]+cut[1])*0.5
			var waist := mid.y >= 1.01 and mid.y <= 1.73
			if not waist or part == Part.SHIRT:
				# Reverse the shared edge so the return has consistent winding.
				var first := poly.find(cut[0])
				var forward := poly[(first+1)%poly.size()] == cut[1]
				var from := cut[1] if forward else cut[0]
				var to := cut[0] if forward else cut[1]
				var a := fit(from,part)
				var b := fit(to,part)
				var c := fit(from,Part.SHORTS) if waist else inner_edge(a)
				var d := fit(to,Part.SHORTS) if waist else inner_edge(b)
				for v in [a,b,c,c,b,d]:
					surface.add_vertex(v.snapped(Vector3.ONE*0.00001))
		for k in range(2,poly.size()):
			for p in [poly[0],poly[k-1],poly[k]]:
				surface.add_vertex(fit(p,part).snapped(Vector3.ONE*0.00001))
	surface.index()
	surface.generate_normals()
	var data := surface.commit_to_arrays()
	Geometry.deform(data,Geometry.silhouette)
	weights.bind(data,part)
	return finish(data,color)

func fit_skin(v: Vector3) -> Vector3:
	var s := signf(v.x)
	var x := absf(v.x)
	if v.y > 2.19 and v.y < 2.60:
		# Let the chest rise into the collar. Tuck the shoulders under the
		# fabric without pinching the centre of the neck.
		var shoulder := smoothstep(0.14,0.49,x)
		var tuck := smoothstep(2.19,2.42,v.y)*(1.0-smoothstep(2.48,2.60,v.y))
		v.x *= 1.0-tuck*(0.06+0.44*shoulder)
		v.z *= 1.0-tuck*(0.045+0.31*shoulder)
	elif v.y < 1.22 and x<0.61:
		v = v.lerp(Vector3(s*0.3,v.y,0.04),0.46*smoothstep(1.0,1.16,v.y))
	elif x > 0.35 and v.y < 2.19 and v.y > 0.98:
		# Measure depth along the slanted sleeve rather than a horizontal cut.
		var depth := v.y-2.01-0.46*(x-0.72)
		var axis := Vector3(s*(0.70-0.50*(v.y-1.91)),v.y,0.015)
		# Keep the elbow round through flexion. Most of the taper belongs
		# inside the sleeve, beyond the visible part of the upper arm.
		var inside := smoothstep(-0.065,0.185,depth)
		var elbow := smoothstep(1.72,2.06,v.y)
		var upper := v.lerp(axis,0.13*elbow+0.43*inside)
		var forearm := Vector3(s*clampf(0.87-0.40*(v.y-1.50),0.71,0.90),v.y,clampf(0.17-0.43*(v.y-1.50),0.03,0.25))
		var slim := (0.055+0.08*smoothstep(1.23,1.52,v.y))*(1.0-smoothstep(1.57,1.91,v.y))
		var arm := lerpf(smoothstep(0.585,0.62,x),smoothstep(0.35,0.42,x),smoothstep(1.68,1.80,v.y))
		v = v.lerp(upper.lerp(forearm,slim),arm)
	return v

func uncovered() -> ArrayMesh:
	var protected_regions := Mask.HAND | Mask.FOREARM | Mask.FOOT | Mask.NECK | Mask.HEAD
	body[Mesh.ARRAY_INDEX] = anatomy.exposed(body,protected_regions,visible_skin)
	Geometry.deform(body,fit_skin,anatomy.pins(Mask.HAND))
	return finish(body,Color("e89868"))

func visible_skin(p: Vector3) -> bool:
	var arm := absf(p.x)>clampf(0.48+0.27*(1.88-p.y),0.415,0.60) and p.y<2.21+0.46*(absf(p.x)-0.72)
	var chest := p.z>0.10 and p.y>2.11 and absf(p.x)<0.27
	return p.y<1.16 or (p.y>2.415 and absf(p.x)<0.36) or arm or chest

func finish(data: Array, color: Color) -> ArrayMesh:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.78
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,material)
	print(color," triangles ",mesh.surface_get_array_index_len(0)/3)
	return mesh
