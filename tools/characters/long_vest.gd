extends "res://tools/characters/long.gd"

func _init() -> void:
	neck_cut = 2.34
	wrist_floor = 1.0
	waist_cut = 0.98
	shoe_cut = 0.38

func dress(outfit: Outfit) -> void:
	weights.hip_blend = Vector2(0.91,1.30)
	var wrap := SurfaceTool.new()
	wrap.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kept := PackedInt32Array()
	for i in range(0,triangles.size(),3):
		var p := Vector3.ZERO
		for k in 3:
			p += source_points[triangles[i+k]]/3.0
		var edge := wrap_edge(p)
		if p.y>edge:
			for k in 3:
				var v := source_points[triangles[i+k]]
				var tuck := 1.0-smoothstep(0.0,0.075,v.y-wrap_edge(v))
				v.y += 0.20
				v.z -= 0.037
				v.x *= 1.04-0.13*tuck
				v.z *= 1.05-0.14*tuck
				wrap.add_vertex(v)
		elif p.y<neck_cut and not (p.y>1.04 and p.y<1.56 and (absf(p.x)>0.56 or (absf(p.x)>0.49 and p.z>0.32))) and not (p.y>2.1 and p.z< -0.225):
			kept.append_array(triangles.slice(i,i+3))
	triangles = kept
	add_underwrap(wrap)
	# Folded cloth hanging behind the ear, bound to the head.
	for i in 2:
		var strip := SphereMesh.new()
		strip.radial_segments = 12
		strip.rings = 8
		var faces := strip.get_faces()
		for j in faces.size():
			var k := j-j%3
			if (faces[k+1]-faces[k]).cross(faces[k+2]-faces[k]).length_squared()<0.00000001:
				continue
			var v := faces[j]
			# Flatten the ends and flare the trailing fabric.
			v.x *= 1.13-0.38*v.y
			v.y = 0.50*tanh(3.7*v.y)/tanh(1.85)
			wrap.add_vertex(Vector3(0.443+i*0.112-(v.y*0.166),2.92+i*0.064+v.y*0.91,-0.32+v.z*0.21-0.045*i)+Vector3.RIGHT*v.x*0.235)
	wrap.index()
	wrap.generate_normals()
	var arrays := wrap.commit_to_arrays()
	var bones := PackedInt32Array()
	var values := PackedFloat32Array()
	var head := weights.bone_names.find("Head")
	for v in arrays[Mesh.ARRAY_VERTEX]:
		bones.append_array([head,0,0,0])
		values.append_array([1.0,0.0,0.0,0.0])
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = values
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	outfit.accessories.append(mesh)
	var vertices: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		if vertices[i].z>0 and vertices[i].y>2.1:
			vertices[i].z *= lerpf(0.62,1.0,smoothstep(2.31,2.51,vertices[i].y))
	body[Mesh.ARRAY_VERTEX] = vertices
	super.dress(outfit)
	outfit.shirt = soften_hem(outfit.shirt)
	outfit.shorts = soften_hem(outfit.shorts)

# The scan joins the tunic to the trousers. Apply the same field on both
# sides of the material seam and fade the opposing thigh out at the slits.
func soften_hem(mesh: ArrayMesh) -> ArrayMesh:
	var data := mesh.surface_get_arrays(0)
	var joints: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var influence: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var left := weights.bone_names.find("LeftUpLeg")
	var right := weights.bone_names.find("RightUpLeg")
	for i in data[Mesh.ARRAY_VERTEX].size():
		var p: Vector3 = data[Mesh.ARRAY_VERTEX][i]
		if p.y<0.86 or p.y>1.31 or absf(p.x)>0.27:
			continue
		var mix_amount := 0.5*(1.0-smoothstep(0.0,0.22,absf(p.x)))*smoothstep(0.86,1.04,p.y)
		for k in range(i*4,i*4+3):
			if joints[k] in [left,right] and influence[k]>0.0:
				joints[i*4+3] = right if joints[k]==left else left
				influence[i*4+3] = influence[k]*mix_amount
				influence[k] *= 1.0-mix_amount
				break
	data[Mesh.ARRAY_BONES] = joints
	data[Mesh.ARRAY_WEIGHTS] = influence
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result

# Continuous folded lower edge, rising above the brows and dipping at the nape.
func add_underwrap(st: SurfaceTool) -> void:
	var previous := PackedVector3Array()
	for i in 65:
		var a := TAU*i/64.0
		var front := maxf(0.0,cos(a))
		var y := 3.235+0.39*pow(front,2)-0.175*maxf(0.0,-cos(a))
		var row := PackedVector3Array()
		for j in 13:
			var b := TAU*j/12.0
			var r := 0.535+0.108*cos(b)-0.066*front
			row.append(Vector3(r*sin(a),y+0.141*sin(b),r*cos(a)-0.022))
		if i>0:
			for j in 12:
				for v in [previous[j],previous[j+1],row[j],row[j],previous[j+1],row[j+1]]:
					st.add_vertex(v)
		previous = row

func wrap_edge(p: Vector3) -> float:
	return 3.265-0.46*absf(p.x)-0.39*smoothstep(0.0,0.39,-p.z)

func add_collar(surface: SurfaceTool) -> void:
	preload("res://tools/characters/kurta.gd").new().add_collar(surface)

func cuff_distance(p: Vector3) -> float:
	return p.y-1.58-0.40*(absf(p.x)-0.81)

func fit(p: Vector3) -> Vector3:
	var arm := smoothstep(0.48,0.63,absf(p.x))*smoothstep(1.3,1.6,p.y)
	var shoulder := smoothstep(1.8,2.34,p.y)
	p.x *= 1.0-0.11*smoothstep(0.42,0.55,absf(p.x))*(1.0-arm)*smoothstep(1.0,1.2,p.y)*(1.0-smoothstep(1.4,1.55,p.y))
	p.z -= 0.094-0.027*arm
	p.z *= 1.0-0.10*(1.0-arm)*(1.0-shoulder)
	p.y += 0.037*smoothstep(2.12,2.34,p.y)*(1.0-smoothstep(0.25,0.54,absf(p.x)))
	p.y += 0.015*arm+0.116*shoulder+0.065*(1.0-smoothstep(0.0,0.31,absf(p.y-0.98)))
	p.x *= 0.97+0.07*shoulder+0.05*arm
	return p
