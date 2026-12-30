extends "res://tools/characters/whole_long.gd"
## Suit jacket over trousers. The sculpted shirt collar and tie knot are too
## soft to read, so both stay as separate pieces that follow the jacket.
const Suit = preload("res://tools/characters/suit.gd")
var cloth: Array[Dictionary] = []

func _init() -> void:
	arm_top = 1.84
	waist_cut = 1.305
	shoe_cut = 0.291
	rim = [Vector3(0,2.442,0),Vector3(15,2.462,0),Vector3(30,2.478,0),Vector3(60,2.490,0),
		Vector3(90,2.496,0),Vector3(120,2.512,0),Vector3(150,2.530,0),Vector3(180,2.540,0)]
	collar_front = Vector3(0,2.440,0.20)
	collar_back = Vector3(0,2.540,-0.205)

func dress(outfit: Outfit) -> void:
	weights.hip_blend = Vector2(1.04,1.40)
	super.dress(outfit)
	var tailor := Suit.new()
	tailor.weights = weights
	for knot in [false,true]:
		outfit.accessories.append(follow(tailor.neckwear(knot)))

# The jacket closes right under the donor jaw, without any visible neck.
func collar_line(p: Vector3) -> float:
	return Shell.sample(rim,rad_to_deg(atan2(absf(p.x),p.z-0.03))).y-p.y

# Crease between the shirt cuff and the hand.
func cuff_line(p: Vector3) -> float:
	return p.y-1.486-0.34*(absf(p.x)-0.80)-0.317*(p.z-0.15)

# The donor arms already follow the rig, so only the trunk is reshaped.
func settle(p: Vector3, on_arm: bool) -> Vector3:
	var limb := 1.0-smoothstep(1.62,arm_top,p.y) if on_arm else 0.0
	var shoulder := smoothstep(1.88,2.3,p.y)
	var calf := (1.0-smoothstep(0.42,1.24,p.y))*(1.0-limb)
	p.x *= 1.0+0.045*shoulder
	p.x += signf(p.x)*calf*0.019
	p.z = lerpf((p.z-0.065)*(1.0+0.09*shoulder)+0.04,p.z,limb)
	p.z -= 0.035*calf
	# Keep the thumb tips out of the thighs.
	if on_arm:
		p.x += signf(p.x)*0.09*(1.0-smoothstep(0.52,0.70,absf(p.x)))*(1.0-smoothstep(1.46,1.60,p.y))
	# Clear the wider Base15 neck, and stay under its jaw at the front.
	var open := smoothstep(2.38,2.48,p.y)*(1.0-smoothstep(0.26,0.34,absf(p.x)))
	var out := Vector3(p.x,0,p.z-0.03).normalized()
	p.y += 0.079*shoulder-0.032*smoothstep(2.40,2.56,p.y)*smoothstep(-0.05,0.10,p.z)
	p.z += 0.018*shoulder*smoothstep(0.08,0.22,p.z)
	return p+out*0.014*open

# Narrow the base of the neck, so it rises from inside the collar.
func tuck_neck() -> void:
	super.tuck_neck()
	var vertices: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var p := vertices[i]
		if p.y<2.30 or p.y>2.64:
			continue
		var radius := Vector2(p.x,p.z-0.03).length()
		var amount := 0.15*(1.0-smoothstep(2.53,2.64,p.y))*(1.0-smoothstep(0.30,0.36,radius))
		vertices[i] = Vector3(p.x*(1.0-amount),p.y,lerpf(p.z,0.03,amount))
	body[Mesh.ARRAY_VERTEX] = vertices

func spread(p: Vector3, on_arm: bool) -> float:
	return 0.6*(smoothstep(1.64,1.78,p.y) if on_arm else smoothstep(1.40,1.52,p.y))

func adjust(field: Array[Dictionary], parts: PackedInt32Array) -> void:
	# Separate jacket and trousers along the crease under the sculpted hem.
	var hem := shell.seam(hem_line,Vector3(0,1.424,0.41),Vector3(0,1.375,-0.29))
	var jacket := shell.flood(hem,func(p): return p.y>1.7 and p.y<2.0)
	for i in parts.size():
		if parts[i]==Piece.SHIRT or parts[i]==Piece.PANTS:
			parts[i] = Piece.SHIRT if jacket[i] else Piece.PANTS
	# Recess the sculpted knot behind the separate one.
	for i in shell.points.size():
		var p := shell.points[i]
		if p.z>0.15:
			shell.points[i].z -= 0.035*smoothstep(2.36,2.44,p.y)*(1.0-smoothstep(0.07,0.13,absf(p.x)))*smoothstep(0.20,0.25,p.z)
	cloth = field.duplicate()

# Same crease in fitted coordinates. The front opens in an inverted V.
func hem_line(p: Vector3) -> float:
	var x := absf(p.x)
	var front := 1.29+0.134*(1.0-smoothstep(0.0,0.36,x))
	var back := 1.305+0.06*(1.0-smoothstep(0.0,0.15,x))
	return p.y-lerpf(back,front,smoothstep(-0.05,0.10,p.z))

# Copy the weights of the jacket underneath, so collar and tie never slide on it.
func follow(mesh: ArrayMesh) -> ArrayMesh:
	var data := mesh.surface_get_arrays(0)
	var joints := PackedInt32Array()
	var amounts := PackedFloat32Array()
	for p: Vector3 in data[Mesh.ARRAY_VERTEX]:
		var w := {}
		for i in cloth.size():
			var d := p.distance_squared_to(shell.points[i])
			if d>0.04:
				continue
			for joint in cloth[i]:
				w[joint] = w.get(joint,0.0)+cloth[i][joint]*exp(-d/0.003)
		var keys := w.keys()
		keys.sort_custom(func(a,b): return w[a]>w[b])
		var total := 0.0
		for k in mini(4,keys.size()):
			total += w[keys[k]]
		assert(total>0.0,"Neckwear is away from the jacket")
		for k in 4:
			joints.append(keys[k] if k<keys.size() else 0)
			amounts.append(w[keys[k]]/total if k<keys.size() else 0.0)
	data[Mesh.ARRAY_BONES] = joints
	data[Mesh.ARRAY_WEIGHTS] = amounts
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result
