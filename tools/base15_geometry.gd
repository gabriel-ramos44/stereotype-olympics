extends RefCounted
## Offline only. Apply the common proportions once, after the base UV unwrap.
static func silhouette(p: Vector3) -> Vector3:
	var head_mix := smoothstep(2.51,2.85,p.y)
	var waist := smoothstep(0.80,1.09,p.y)*(1.0-smoothstep(1.52,2.23,p.y))
	var upper := smoothstep(1.42,2.04,p.y)*(1.0-smoothstep(2.35,2.64,p.y))
	var hand := smoothstep(0.64,0.74,absf(p.x))*(1.0-smoothstep(1.60,2.05,p.y))
	var width := 1.0-0.09*head_mix-0.11*waist-0.045*upper
	var depth := 1.0-0.065*head_mix-0.115*waist-0.04*upper
	# Taper into the palm around the wrist, without pulling the thumb into the hip.
	var palm := hand*(1.0-smoothstep(1.38,1.62,p.y))
	var wrist := Vector3(signf(p.x)*0.885,1.49,0.20)
	p = p.lerp(wrist,0.115*palm)
	p.x *= lerpf(width,0.955,hand)
	p.z *= lerpf(depth,0.95,hand)
	return p


# Curl the free end toward the fingers. Only apply to the hand/forearm
# region of the body, since the thigh shares the thumb's lateral range.
static func thumb(p: Vector3) -> Vector3:
	var tip := (1.0-smoothstep(0.575,0.76,absf(p.x)))*smoothstep(0.07,0.205,p.z)
	tip *= 1.0-smoothstep(1.47,1.72,p.y)
	p.x += signf(p.x)*(0.043-0.11*(p.y-1.42))*tip
	p.y -= 0.023*tip
	p.z = lerpf(p.z,0.325,0.09*tip)-0.022*tip
	return p

static func deform(data: Array, transform_point: Callable, pinned := PackedByteArray()) -> void:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	for i in points.size():
		if not pinned.is_empty() and pinned[i]:
			continue
		var p := points[i]
		points[i] = transform_point.call(p)
		if points[i].is_equal_approx(p):
			continue
		# Carry smooth normals across the UV seams of the fitted mesh.
		var jacobian := Basis.IDENTITY
		for axis in 3:
			var step := Basis.IDENTITY[axis]*0.001
			jacobian[axis] = (Vector3(transform_point.call(p+step))-Vector3(transform_point.call(p-step)))*500.0
		if jacobian.determinant()>0.001:
			normals[i] = (jacobian.inverse().transposed()*normals[i]).normalized()
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
