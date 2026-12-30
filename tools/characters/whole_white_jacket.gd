extends "res://tools/characters/whole_long.gd"
## White jacket with an open pointed collar over white trousers.
const COLLAR := Piece.HANDS+1
## Creases under the sculpted edges, as [angle from the front, height, unused].
const HEM: Array[Vector3] = [Vector3(0,1.290,0),Vector3(35,1.292,0),Vector3(58,1.278,0),Vector3(66,1.296,0),
	Vector3(75,1.355,0),Vector3(90,1.388,0),Vector3(105,1.396,0),Vector3(120,1.380,0),Vector3(135,1.364,0),
	Vector3(150,1.325,0),Vector3(165,1.296,0),Vector3(180,1.302,0)]
const LEAF: Array[Vector3] = [Vector3(0,2.215,0),Vector3(15,2.282,0),Vector3(30,2.328,0),Vector3(40,2.390,0),
	Vector3(52,2.441,0),Vector3(63,2.445,0),Vector3(73,2.431,0),Vector3(77,2.402,0),Vector3(82,2.415,0),
	Vector3(98,2.442,0),Vector3(124,2.444,0),Vector3(136,2.431,0),Vector3(180,2.422,0)]
## Half width of the opening below the last button, as [height, half width, unused].
const VENT: Array[Vector3] = [Vector3(1.29,0.150,0),Vector3(1.335,0.136,0),Vector3(1.353,0.106,0),
	Vector3(1.394,0.070,0),Vector3(1.441,0.045,0),Vector3(1.503,0.0,0)]

func _init() -> void:
	arm_top = 1.87
	crease = [Vector3(0,2.226,0.243),Vector3(15,2.285,0.216),Vector3(30,2.345,0.200),Vector3(45,2.400,0.183),
		Vector3(60,2.445,0.181),Vector3(75,2.505,0.186),Vector3(90,2.535,0.197)]
	rim = [Vector3(0,2.560,0),Vector3(75,2.550,0),Vector3(90,2.545,0),Vector3(105,2.568,0),
		Vector3(120,2.583,0),Vector3(180,2.590,0)]
	collar_front = Vector3(0,2.226,0.273)
	collar_back = Vector3(0,2.590,-0.190)

func dress(outfit: Outfit) -> void:
	# Keep the jacket hem on the pelvis when one thigh lifts.
	weights.hip_blend = Vector2(0.98,1.28)
	shell = Shell.new(source_points,triangles,ceiling,arm_top)
	shell.keep_marked(shell.flood(shell.seam(collar_line,collar_front,collar_back),func(p): return p.y<1.6))
	shell.keep_largest()
	shell.connect_faces()
	shell.measure_thumbs()
	var parts := divide()
	# Leave the edges at the centre alone, or the V loses its point.
	shell.relax(shell.border(parts,func(_a,b,p): return b<0 and p.y>2.0 and (absf(p.x)>0.02 or p.z<0.0)),30)
	var trim := between(parts,Piece.SHIRT,COLLAR)
	shell.relax(trim.filter(func(edge): return shell.points[edge.x].y>1.8 and (absf(shell.points[edge.x].x)>0.02 or shell.points[edge.x].z<0.0)),14)
	shell.relax(trim.filter(func(edge): return shell.points[edge.x].y<1.8),5)
	var cuffs := between(parts,Piece.SHIRT,Piece.HANDS)
	shell.relax(cuffs,20)
	var waist := between(parts,Piece.SHIRT,Piece.PANTS)+between(parts,COLLAR,Piece.PANTS)
	shell.relax(waist,12)
	shell.relax(between(parts,Piece.PANTS,Piece.SHOES),12)
	var trunk := PackedVector3Array()
	for p in shell.points:
		var q := settle(p,false)
		# The collar belongs to the neck. Never let it follow the head.
		q.y = minf(q.y,2.46)
		trunk.append(q)
	var field := shell.bind(weights,trunk,shell.points,spread)
	for i in shell.points.size():
		shell.points[i] = settle(shell.points[i],shell.arm[i]!=0)
		field[i] = Shell.steady(weights,shell.points[i],field[i])
	shell.relax_weights(cuffs,field,30)
	shell.relax_weights(waist,field,30)
	var before := shell.faces.size()
	shell.roll_edges(tuck_collar,func(p): return p.y>2.0,field)
	for i in range(before,shell.faces.size(),3):
		parts.append(COLLAR)
	var pieces := shell.build(field,parts,COLLAR+1)
	outfit.shirt = pieces[Piece.SHIRT]
	outfit.shorts = pieces[Piece.PANTS]
	outfit.footwear = pieces[Piece.SHOES]
	outfit.limbs = pieces[Piece.HANDS]
	outfit.accessories.append(pieces[COLLAR])
	tuck_neck()
	outfit.exposed_body = uncovered()

func between(parts: PackedInt32Array, one: int, two: int) -> Array[Vector2i]:
	return shell.border(parts,func(a,b,_p): return mini(a,b)==mini(one,two) and maxi(a,b)==maxi(one,two))

# Materials meet on the creases of the scan, so every painted edge is sculpted.
func divide() -> PackedInt32Array:
	var loops := shell.seam(leaf_line,Vector3(0,2.212,0.330),Vector3(0,2.422,-0.213))
	loops.merge(shell.seam(waist_line,Vector3(0,1.290,0.333),Vector3(0,1.302,-0.240)))
	loops.merge(shell.seam(vent_line,Vector3(0,1.290,0.333),Vector3(0,1.503,0.364)))
	for side in [-1.0,1.0]:
		loops.merge(shell.seam(cuff_line,Vector3(0.85*side,1.564,0.290),Vector3(0.83*side,1.430,0.040)))
		loops.merge(shell.seam(ankle_line,Vector3(0.39*side,0.280,0.180),Vector3(0.36*side,0.224,-0.208)))
	var marks := {
		Piece.SHIRT:shell.flood(loops,func(p): return p.y>1.6 and p.y<1.8 and absf(p.x)<0.3),
		Piece.PANTS:shell.flood(loops,func(p): return p.y>0.6 and p.y<0.9 and absf(p.x)<0.6),
		Piece.SHOES:shell.flood(loops,func(p): return p.y<0.1),
		Piece.HANDS:shell.flood(loops,func(p): return p.y>1.0 and p.y<1.3 and absf(p.x)>0.8)}
	var parts := PackedInt32Array()
	parts.resize(shell.faces.size()/3)
	parts.fill(COLLAR)
	for part in marks:
		for i in parts.size():
			if marks[part][i]:
				parts[i] = part
	return parts

static func around(p: Vector3) -> float:
	return rad_to_deg(atan2(absf(p.x),p.z-0.03))

func leaf_line(p: Vector3) -> float:
	return p.y-Shell.sample(LEAF,around(p)).y

static func waist_line(p: Vector3) -> float:
	return p.y-Shell.sample(HEM,around(p)).y

# The lining shown in the front opening shares the material of the collar.
static func vent_line(p: Vector3) -> float:
	return maxf(absf(p.x)-Shell.sample(VENT,p.y).y,-waist_line(p))

static func ankle_line(p: Vector3) -> float:
	return p.y-0.224-0.056*smoothstep(0.04,0.18,p.z)

# Positive on the sleeve. The donor cuff is a tilted ring around the wrist.
func cuff_line(p: Vector3) -> float:
	return cuff_height(p)

static func cuff_height(p: Vector3) -> float:
	return p.y-1.487-0.41*(absf(p.x)-0.83)-0.52*(p.z-0.15)

# The donor arms already follow the rig, so only the trunk is reshaped.
func settle(p: Vector3, on_arm: bool) -> Vector3:
	var limb := 1.0-smoothstep(1.70,arm_top,p.y) if on_arm else 0.0
	var shoulder := smoothstep(1.88,2.3,p.y)
	var calf := (1.0-smoothstep(0.42,1.24,p.y))*(1.0-limb)
	p.x *= 1.0+0.045*shoulder
	p.x += signf(p.x)*calf*0.019
	p.z = lerpf((p.z-0.065)*(1.0+0.09*shoulder)+0.04,p.z,limb)
	p.z -= 0.035*calf
	# Lower the top of the collar to clear the Base15 jaw and nape.
	p.y += 0.079*shoulder-0.032*smoothstep(2.40,2.56,p.y)
	p.z += 0.018*shoulder*smoothstep(0.08,0.22,p.z)
	return p

# Keep the skin close behind the open V.
func tuck_neck() -> void:
	var vertices: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var p := vertices[i]
		if p.z>0.10 and p.y>2.10 and p.y<2.55:
			vertices[i].z -= 0.02-0.014*smoothstep(2.24,2.38,p.y)
	body[Mesh.ARRAY_VERTEX] = vertices

func neck_skin(p: Vector3) -> bool:
	var opening := minf(2.50,2.23+1.2*absf(p.x)) if p.z>0.05 else 2.44
	return p.y>2.5 or (p.y>opening and absf(p.x)<0.24)
