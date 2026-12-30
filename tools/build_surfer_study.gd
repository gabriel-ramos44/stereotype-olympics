extends SceneTree
## Offline variant. Keep all original skin weights, UV channels and cloth masks.
const BASE = preload("res://assets/characters/appearances/australian_surfer.tres")
const MODEL = preload("res://assets/reanimated-char/character-medium.glb")
const OUTPUT = "res://assets/characters/surfer_study.res"

func _initialize() -> void:
	var model := MODEL.instantiate()
	var body: MeshInstance3D = model.find_children("*","MeshInstance3D",true,false)[0]
	var head := Transform3D.IDENTITY
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"Head":
			head = body.skin.get_bind_pose(i)
	model.free()
	var style = BASE.duplicate()
	style.portrait_outfit_mesh = reshape(BASE.portrait_outfit_mesh, Transform3D.IDENTITY)
	style.portrait_hair = reshape(BASE.portrait_hair, head)
	var gold := BASE.portrait_hair.surface_get_material(0).duplicate() as ShaderMaterial
	gold.set_shader_parameter("tint", Color("ffbf54"))
	style.portrait_hair.surface_set_material(0,gold)
	style.portrait_outfit_detail = null
	var drawing := Image.new()
	if drawing.load_svg_from_string(FileAccess.get_file_as_string("res://assets/characters/faces/australian_surfer/study.svg"),2.0) != OK:
		quit(1)
		return
	style.expression_atlas = ImageTexture.create_from_image(drawing)
	quit(ResourceSaver.save(style,OUTPUT,ResourceSaver.FLAG_COMPRESS))

func sculpt(p: Vector3) -> Vector3:
	var x := absf(p.x)
	if p.y > 2.50:
		# Blend the original rounded cranium toward a superellipsoid.
		var center := Vector3(0,3.17,0)
		var offset := p-center
		var q := offset/Vector3(0.48,0.62,0.57)
		var square := q*q
		var ratio := q.length()/maxf(0.001,sqrt(square.length()))
		var jaw := 1.0-smoothstep(2.79,3.23,p.y)
		offset *= lerpf(1.0,ratio,0.30+0.29*jaw)
		offset *= Vector3(1.145-0.04*jaw,0.92,0.93)
		offset.y -= 0.036
		var front := smoothstep(0.22,0.55,p.z)
		offset.y -= 0.045*front*smoothstep(2.68,3.05,p.y)*(1.0-smoothstep(3.2,3.50,p.y))
		var ear := Vector2((p.y-3.08)/0.14,(p.z-0.09)/0.096)
		offset.x += signf(p.x)*0.061*exp(-0.82*ear.length_squared()*ear.length_squared())*smoothstep(0.39,0.45,x)
		offset.z += 0.016*jaw*front
		# Keep the raised forelock close to the forehead.
		offset.z -= 0.085*smoothstep(3.27,3.62,p.y)*smoothstep(0.38,0.70,p.z)
		offset.z -= 0.058*smoothstep(0.49,0.62,p.z)*(1.0-smoothstep(3.43,3.58,p.y))*smoothstep(3.22,3.36,p.y)
		return p.lerp(center+offset,smoothstep(2.50,2.68,p.y))
	if p.y < 1.47:
		# Straighten the calf, preserving the sandal fit.
		var axis := Vector3(signf(p.x)*0.334,p.y,0)
		var calf := smoothstep(0.21,0.32,p.y)*(1.0-smoothstep(0.43,0.76,p.y))
		return axis+(p-axis)*(1.0+0.22*calf-0.13*exp(-pow((p.y-0.51)/0.11,2.0)))
	var arm := smoothstep(0.68,0.94,x)
	var wrist := Vector3(p.x,2.245,0)
	var volume := 0.015+0.23*smoothstep(1.25,1.48,x)
	var result := p+(p-wrist)*arm*volume
	var waist := (1.0-smoothstep(1.54,2.30,p.y))*smoothstep(1.47,1.56,p.y)
	result.z *= 1.0-0.17*waist
	result.x *= 1.0-0.055*waist
	return result

func reshape(source: ArrayMesh, bind: Transform3D) -> ArrayMesh:
	var data := source.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = data[Mesh.ARRAY_TANGENT]
	var inverse := bind.affine_inverse()
	for i in points.size():
		var p := inverse*points[i]
		var target := sculpt(p)
		points[i] = bind*target
		# Transform the tangent frame with the local derivative of the sculpt.
		var jac := Basis.IDENTITY
		for k in 3:
			var d := Basis.IDENTITY[k]*0.001
			jac[k] = (sculpt(p+d)-sculpt(p-d))*500.0
		jac = bind.basis*jac*inverse.basis
		normals[i] = (jac.inverse().transposed()*normals[i]).normalized()
		var j := 4*i
		var t := (jac*Vector3(tangents[j],tangents[j+1],tangents[j+2])).normalized()
		for k in 3:
			tangents[j+k] = t[k]
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh
