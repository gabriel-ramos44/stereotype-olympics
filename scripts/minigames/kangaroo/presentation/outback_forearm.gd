extends RefCounted
## Camera-space left forearm. Rings follow the wrist into the folded paw.
var mesh := ArrayMesh.new()
var verts := PackedVector3Array()
var normals := PackedVector3Array()
var coords := PackedVector2Array()
var indices := PackedInt32Array()

func tube(points: Array, radii: Array, sides: int, fur: bool) -> void:
	var start := verts.size()
	var length := 0.0
	for i in points.size():
		var a := maxi(i-1,0)
		var b := mini(i+1,points.size()-1)
		var axis: Vector3 = points[b]-points[a]
		var slope: float = (radii[b]-radii[a])/axis.length()
		var u := axis.normalized().cross(Vector3.BACK).normalized()
		var v := axis.normalized().cross(u)
		length += points[i].distance_to(points[a])
		for j in sides+1:
			var angle := TAU*j/sides
			var radial := u*cos(angle)+v*sin(angle)
			verts.append(points[i]+radial*radii[i])
			normals.append((radial-axis.normalized()*slope).normalized())
			coords.append(Vector2(float(j)/sides,length if fur else .6+length))
			if i and j:
				var n := start+i*(sides+1)+j
				indices.append_array(PackedInt32Array([n-sides-2,n-1,n,n-sides-2,n,n-sides-1]))

func build() -> ArrayMesh:
	tube([Vector3(-.34,-.39,-.33),Vector3(-.285,-.315,-.376),
		Vector3(-.233,-.262,-.418),Vector3(-.201,-.232,-.444),
		Vector3(-.18,-.217,-.46),Vector3(-.16,-.21,-.472),
		Vector3(-.141,-.211,-.48),Vector3(-.125,-.221,-.484),
		Vector3(-.114,-.236,-.486),Vector3(-.109,-.252,-.487),
		Vector3(-.11,-.264,-.488),Vector3(-.112,-.269,-.488)],
		[.063,.059,.049,.042,.038,.035,.033,.031,.028,.024,.016,0.0],32,true)
	for i in 4:
		var offset := (i-1.5)*.015
		var p := Vector3(-.111+offset*.91,-.245,-.487+offset*.42)
		var l := .058-.008*absf(i-1.4)
		tube([p,p+Vector3(.004+offset*.12,-.018,.002),p+Vector3(.003+offset*.14,-l*.64,.005),
			p+Vector3(-.002+offset*.11,-l*.88,.007),p+Vector3(-.008+offset*.11,-l,.006),p+Vector3(-.012+offset*.11,-l-.002,.004)],
			[.011,.010,.0097,.009,.007,0.0],12,false)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/kangaroo/forearm.gdshader")
	mesh.surface_set_material(0,material)
	return mesh
