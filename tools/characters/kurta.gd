extends "res://tools/characters/long.gd"

func _init() -> void:
	neck_cut = 2.458
	wrist_floor = 1.21
	waist_cut = 1.228
	shoe_cut = 0.285

func dress(outfit: Outfit) -> void:
	# The long hem should follow the pelvis rather than either thigh.
	weights.hip_blend = Vector2(0.98,1.255)
	# Drop the donor hands without clipping the wide draped trousers.
	var kept := PackedInt32Array()
	for i in range(0,triangles.size(),3):
		var p := Vector3.ZERO
		for k in 3:
			p += source_points[triangles[i+k]]/3.0
		var hand_edge := lerpf(0.65,0.54,smoothstep(1.17,1.245,p.y))
		if p.y>1.045 and p.y<1.51 and (absf(p.x)>hand_edge or (p.y>1.23 and absf(p.x)>0.492 and p.z>0.25)):
			continue
		kept.append_array(triangles.slice(i,i+3))
	triangles = kept
	var vertices: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var p := vertices[i]
		if p.z>0 and p.y>2.10 and p.y<2.57:
			vertices[i].z *= 0.70+0.30*smoothstep(2.36,2.51,p.y)
		elif p.z<0 and p.y>2.10 and p.y<2.48:
			vertices[i].z *= 0.76+0.24*smoothstep(2.30,2.48,p.y)
	body[Mesh.ARRAY_VERTEX] = vertices
	super.dress(outfit)
	outfit.accessories.append(embroidery(outfit.shirt))

# Project the relief onto the actual cloth and use the same skinning field.
func embroidery(shirt: ArrayMesh) -> ArrayMesh:
	var surface := shirt.generate_triangle_mesh()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1.0,1.0]:
		for leaf in 7:
			var base := 2.043+leaf*0.049
			var previous := PackedVector3Array()
			for row in 7:
				var t := row/6.0
				var ring := PackedVector3Array()
				var width := sin(PI*t)*0.022+0.001
				for j in 5:
					var u := (j-2)*0.5
					var y := base+t*0.069+u*width
					var x: float = s*((base-2.048)*0.49+0.019+t*0.087-u*width*0.72)
					var hit := surface.intersect_segment(Vector3(x,y,0.6),Vector3(x,y,0))
					assert(not hit.is_empty())
					var point: Vector3 = hit.position
					point.z += 0.006+0.016*exp(-pow((y-2.30)/0.085,2))+0.017*sin(PI*t)*(1.0-absf(u))
					ring.append(point)
				if row>0:
					for j in 4:
						var face := [previous[j],previous[j+1],ring[j],ring[j],previous[j+1],ring[j+1]]
						if s<0: face.reverse()
						for p in face: st.add_vertex(p)
				previous = ring
	st.index()
	st.generate_normals()
	var data := st.commit_to_arrays()
	weights.bind(data,Part.FIELD_SUIT)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result

func add_collar(surface: SurfaceTool) -> void:
	# A continuous standing collar with a shallow dip at the front.
	var profile := [Vector2(0.252,2.367),Vector2(0.284,2.417),Vector2(0.288,2.501),
		Vector2(0.276,2.522),Vector2(0.249,2.526),Vector2(0.194,2.477)]
	var previous := PackedVector3Array()
	for i in 65:
		var a := TAU*i/64.0
		var ring := PackedVector3Array()
		for pt in profile:
			var dip := 0.065*pow(maxf(cos(a),0.0),70)
			var z: float = pt.x*cos(a)*(1.0 if cos(a)>0 else 0.94)
			ring.append(Vector3(pt.x*sin(a),pt.y-dip,z))
		if i>0:
			for k in range(1,ring.size()):
				for v in [previous[k-1],previous[k],ring[k-1],previous[k],ring[k],ring[k-1]]:
					surface.add_vertex(v)
		previous = ring

func cuff_distance(p: Vector3) -> float:
	return p.y-1.565-0.38*(absf(p.x)-0.795)

func cuff_inner(p: Vector3) -> Vector3:
	return p.lerp(Vector3(signf(p.x)*0.83,1.66,0.14),0.56)

func fit(p: Vector3) -> Vector3:
	var x := absf(p.x)
	var shoulder := smoothstep(1.92,2.32,p.y)
	var sleeve := smoothstep(0.47,0.61,x)*smoothstep(1.31,1.52,p.y)
	var wrist := sleeve*(1.0-smoothstep(1.59,2.13,p.y))
	var collar := smoothstep(2.35,2.47,p.y)*(1.0-smoothstep(0.19,0.35,x))
	p.x *= 1.0+0.042*sleeve+0.043*shoulder-0.22*collar
	p.z += 0.046*sleeve-0.035*(1.0-sleeve)
	p.z += 0.045*shoulder*smoothstep(0.06,0.20,p.z)
	p.y += 0.052*wrist+0.078*shoulder-0.045*collar
	# Keep the donor neckline below the standing collar, including the shoulders.
	var neckline := 1.0-smoothstep(0.32,0.52,Vector2(p.x,p.z).length())
	p.y -= maxf(0.0,p.y-2.408)*neckline
	# Leave room for the base wrist to rotate inside the gold band.
	var band := wrist*(1.0-smoothstep(1.70,1.83,p.y))
	var axis := Vector3(signf(p.x)*0.83,p.y,0.14)
	p += (p-axis)*0.09*band
	return p
