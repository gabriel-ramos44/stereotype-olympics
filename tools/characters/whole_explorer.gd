extends "res://tools/characters/whole_long.gd"
## Field shirt with an open collar, belted cargo trousers and boots.

## Lower edge of the back collar, as [angle from the front, height, unused].
const FOLD: Array[Vector3] = [Vector3(80,2.548,0),Vector3(100,2.550,0),Vector3(110,2.535,0),Vector3(120,2.516,0),
	Vector3(135,2.505,0),Vector3(150,2.500,0),Vector3(180,2.493,0)]
const LIP := 0.018

func _init() -> void:
	# Middle of the belt, so the painted edges stay clear of the cut.
	waist_cut = 1.618
	shoe_cut = 0.407
	crease = [Vector3(0,2.350,0.262),Vector3(13,2.400,0.228),Vector3(23,2.448,0.198),Vector3(43,2.507,0.180),
		Vector3(57,2.558,0.170),Vector3(66,2.594,0.182),Vector3(75,2.616,0.192)]
	rim = [Vector3(0,2.600,0),Vector3(60,2.610,0),Vector3(75,2.620,0),Vector3(90,2.632,0),
		Vector3(105,2.642,0),Vector3(130,2.655,0),Vector3(180,2.655,0)]
	collar_front = Vector3(0,2.350,0.289)
	collar_back = Vector3(0,2.655,-0.216)

# As in the base, plus rows of vertices along the back collar. The scan is too
# coarse there to hold a folded edge.
func dress(outfit: Outfit) -> void:
	shell = Shell.new(source_points,triangles,ceiling,arm_top)
	shell.keep_marked(shell.flood(shell.seam(collar_line,collar_front,collar_back),func(p): return p.y<1.6))
	shell.keep_largest()
	shell.split(cuff_line,shell.on_arm)
	shell.connect_faces()
	shell.relax(shell.border([],func(_a,b,p): return b<0 and p.y>2.2),30)
	for height in [0.0,LIP,0.055]:
		shell.split(func(p): return fold_line(p)-height,shell.off_arm)
	shell.connect_faces()
	shell.measure_thumbs()
	var trunk := PackedVector3Array()
	for p in shell.points:
		var q := settle(p,false)
		q.y = minf(q.y,2.46)
		trunk.append(q)
	var field := shell.bind(weights,trunk,shell.points,spread)
	var parts := PackedInt32Array()
	for i in range(0,shell.faces.size(),3):
		parts.append(part_of(shell.center(i),shell.on_arm(shell.faces[i],shell.faces[i+1],shell.faces[i+2])))
	for i in shell.points.size():
		shell.points[i] = settle(shell.points[i],shell.arm[i] != 0)
		field[i] = Shell.steady(weights,shell.points[i],field[i])
	adjust(field,parts)
	var before := shell.faces.size()
	shell.roll_edges(tuck_collar,func(p): return p.y>2.2,field)
	for i in range(before,shell.faces.size(),3):
		parts.append(Piece.SHIRT)
	var pieces := shell.build(field,parts,Piece.size())
	outfit.shirt = pieces[Piece.SHIRT]
	outfit.shorts = pieces[Piece.PANTS]
	outfit.footwear = pieces[Piece.SHOES]
	outfit.limbs = pieces[Piece.HANDS]
	tuck_neck()
	outfit.exposed_body = uncovered()

func above_fold(p: Vector3) -> float:
	return p.y-Shell.sample(FOLD,rad_to_deg(atan2(absf(p.x),p.z-0.03))).y

# Runs out through the open rim at the sides, clear of the front collar.
func fold_line(p: Vector3) -> float:
	return above_fold(p)-smoothstep(0.02,0.10,p.z)

func cuff_line(p: Vector3) -> float:
	return p.y-1.633-0.39*(absf(p.x)-0.86)-0.49*(p.z-0.19)

# The donor arms already follow the rig, so only the trunk is reshaped.
func settle(p: Vector3, on_arm: bool) -> Vector3:
	var limb := 1.0-smoothstep(1.74,arm_top,p.y) if on_arm else 0.0
	var shoulder := smoothstep(1.88,2.3,p.y)
	var calf := (1.0-smoothstep(0.42,1.24,p.y))*(1.0-limb)
	var drop := 0.045*smoothstep(0.44,1.30,p.y)*(1.0-smoothstep(1.70,2.30,p.y))*(1.0-limb)
	var rise := above_fold(p)
	# Flatten the ragged sole of the scan.
	if p.y<0.22:
		p.y *= smoothstep(0.045,0.22,p.y)
	p.x *= 1.0+0.045*shoulder
	p.x += signf(p.x)*calf*0.010
	p.z = lerpf((p.z-0.05)*(1.0+0.05*shoulder)+0.035,p.z,limb)
	p.z -= 0.035*calf
	p.y -= drop
	# Fold the back of the collar over its sculpted crease, and lower that crease
	# so the band stays readable under the skull.
	var back := 1.0-smoothstep(-0.16,0.0,p.z)
	var band := smoothstep(0.0,LIP,rise)*(1.0-smoothstep(0.0,0.14,p.z))*(1.0-smoothstep(0.32,0.38,absf(p.x)))
	p += Vector3(p.x,0,p.z).normalized()*0.026*band
	p.y -= 0.004*band*(1.0-smoothstep(LIP,0.10,rise))
	p.y -= 0.045*back*smoothstep(-0.22,0.0,rise)*(1.0-smoothstep(0.0,0.15,rise))
	p.y -= 0.045*smoothstep(2.50,2.64,p.y)
	return p

# The ledge under each pocket flap folds over itself when the trunk bends.
# Soften it, and spread the bend over the whole chest.
func adjust(field: Array[Dictionary], _parts: PackedInt32Array) -> void:
	shell.smooth(flap_ledge,5)
	for step in 50:
		var next: Array[Dictionary] = field.duplicate()
		for i in shell.points.size():
			var amount := 0.0 if shell.arm[i] or shell.neighbors[i].is_empty() else maxf(chest(shell.points[i]),nape(shell.points[i]))
			if amount>0.0:
				next[i] = Shell.mix_weights(field,i,shell.neighbors[i],amount)
		field.assign(next)

# Both sides of the back fold move together, or it gapes when the neck bends.
# Stop short of the shoulders, whose weights would make the edge jagged.
func nape(p: Vector3) -> float:
	var rise := above_fold(p)+0.045
	return 0.7*(1.0-smoothstep(-0.04,0.10,p.z))*smoothstep(-0.16,-0.08,rise)*(1.0-smoothstep(0.06,0.12,rise))*(1.0-smoothstep(0.17,0.29,absf(p.x)))

func flap_ledge(p: Vector3) -> float:
	var x := absf(p.x)
	var edge := 2.135+1.6*pow(x-0.29,2.0)
	return 0.5*smoothstep(0.18,0.24,p.z)*smoothstep(0.09,0.13,x)*(1.0-smoothstep(0.44,0.48,x))*(1.0-smoothstep(0.025,0.055,absf(p.y-edge)))

func chest(p: Vector3) -> float:
	return 0.7*smoothstep(0.05,0.20,p.z)*smoothstep(1.62,1.74,p.y)*(1.0-smoothstep(2.26,2.36,p.y))

# The open collar shows the throat, so keep its original depth.
func tuck_neck() -> void:
	pass

func neck_skin(p: Vector3) -> bool:
	return p.y>(minf(2.50,2.29+1.1*absf(p.x)) if p.z>0.05 else 2.50)
