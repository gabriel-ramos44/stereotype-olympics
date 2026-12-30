extends "res://tools/characters/long.gd"

var collar: ArrayMesh

func _init() -> void:
	neck_cut = 2.51
	wrist_floor = 1.0
	waist_cut = 1.335
	shoe_cut = 0.28

func dress(outfit: Outfit) -> void:
	# Keep the waistband on the pelvis when one thigh lifts.
	weights.hip_blend = Vector2(1.02,1.32)
	# Keep the base skin visible inside the V, just behind the raised trim.
	var vertices: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var p := vertices[i]
		if p.z>0 and p.y>2.10 and p.y<2.56:
			var chest := 0.86-0.33*smoothstep(0.055,0.17,absf(p.x))
			vertices[i].z *= lerpf(chest,1.0,smoothstep(2.35,2.51,p.y))
	body[Mesh.ARRAY_VERTEX] = vertices
	super.dress(outfit)
	outfit.accessories.append(collar)

# Keep the folded leaf on its own UV island and material. The outer edge
# extends over the shoulder while the inner return stays inside the neck.
func add_collar(_shirt: SurfaceTool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	super.add_collar(st)
	var data := st.commit_to_arrays()
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for i in points.size():
		var p := points[i]
		var outer := smoothstep(0.21,0.31,Vector2(p.x,(p.z-0.023)/0.91).length())
		var front := smoothstep(0.025,0.19,p.z)
		p.x *= 1.0+outer*(0.12-0.40*front)
		p.y += outer*(0.013-0.063*front)
		p.z += front*(0.044+0.067*outer)
		points[i] = p
	st.clear()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point in points:
		st.add_vertex(point)
	st.index()
	st.generate_normals()
	data = st.commit_to_arrays()
	weights.bind(data,Part.FIELD_SUIT)
	collar = ArrayMesh.new()
	collar.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)

const WAIST := 1.35

static func hem(p: Vector3) -> float:
	var opening := (1.0-smoothstep(0.0,0.155,absf(p.x)))*smoothstep(0.18,0.29,p.z)
	return WAIST+0.178*opening

func fit(p: Vector3) -> Vector3:
	var q := super.fit(p)
	var arm := smoothstep(0.46,0.64,absf(p.x))*smoothstep(1.35,1.65,p.y)
	var torso := smoothstep(1.05,1.4,p.y)*(1.0-arm)
	q.z -= 0.055*torso*(1.0-smoothstep(2.10,2.36,p.y))
	q.z += 0.053*arm
	q.x += signf(p.x)*0.06*arm
	q.y += 0.054*torso
	# Tuck the original scan's raised collar under the folded leaf.
	var fold := smoothstep(2.305,2.43,q.y)*smoothstep(0.05,0.18,q.z)*(1.0-smoothstep(0.32,0.45,absf(q.x)))
	fold *= smoothstep(0.105,0.215,absf(q.x))
	q.z -= 0.075*fold
	q.y -= 0.068*fold
	q.x *= 1.0-0.10*fold
	# Recess only the donor neck inside the V, leaving its outer piping intact.
	var inset := smoothstep(2.21,2.28,q.y)*(1.0-smoothstep(0.26,0.302,q.z))
	q.z -= 0.074*inset*smoothstep(0.08,0.155,q.z)*(1.0-smoothstep(0.065,0.14,absf(q.x)))
	# Shape both sides of each join in bind space so shared edges stay sealed.
	if arm<0.01 and q.y<1.65:
		# Drape both panels over the waistband, retaining the front opening.
		var lip := smoothstep(0.0,0.034,q.y-hem(q))*(1.0-smoothstep(1.41,1.54,q.y))
		var ankle := 1.0-smoothstep(0.0,0.052,absf(q.y-0.29))
		q.x *= 1.0+0.044*lip
		q.x = lerpf(q.x,signf(q.x)*0.37,0.095*ankle)
		q.z *= 1.0+0.055*lip-0.09*ankle
		q.y -= 0.017*lip
	return q
