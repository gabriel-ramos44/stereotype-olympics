extends RefCounted

func build(_body: ArrayMesh,head: int,_tint: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bulb := SphereMesh.new()
	bulb.radial_segments = 12
	bulb.rings = 7
	var data := bulb.get_mesh_arrays()
	for i in range(-5,6):
		var t := i/5.0
		var a := absf(t)
		var center := Vector3(0.465*sin(t*1.36),2.59+0.26*a*a,0.386-0.225*a*a)
		var size := Vector3(0.264-0.097*a,0.306+0.47*pow(a,5),0.366+0.03*a)
		var rotation := Basis(Vector3.UP,t*0.78)*Basis(Vector3.BACK,-t*0.22)
		var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for j in ids.size():
			var start := j-j%3
			var u := points[ids[start]]
			if (points[ids[start+1]]-u).cross(points[ids[start+2]]-u).length_squared()<0.00000001:
				continue
			var k := ids[j]
			var p: Vector3 = data[Mesh.ARRAY_VERTEX][k]
			st.set_bones(PackedInt32Array([head,0,0,0]))
			st.set_weights(PackedFloat32Array([1,0,0,0]))
			st.set_normal(rotation*(p/size).normalized())
			var v := center+rotation*(p*size)
			# Round the underside back into the jaw instead of projecting forward.
			v.z -= 0.078*(1.0-smoothstep(2.43,2.63,v.y))
			st.add_vertex(v)
	st.index()
	return st.commit()
