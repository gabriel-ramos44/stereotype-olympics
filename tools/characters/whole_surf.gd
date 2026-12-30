extends "res://tools/characters/short.gd"
## Sleeves, arms, shorts and legs stay one connected donor surface.
## Base15 provides the head, neck, open chest and bare feet.
const Shell = preload("res://tools/base15_shell.gd")
const ARM_TOP := 1.82
const ANKLE := 0.37
const CREASE: Array[Vector3] = [Vector3(0,2.213,0.278),Vector3(10,2.257,0.262),Vector3(16,2.288,0.241),
	Vector3(23,2.309,0.232),Vector3(33,2.341,0.222),Vector3(42,2.358,0.205),Vector3(50,2.378,0.203),
	Vector3(57,2.408,0.196),Vector3(62,2.426,0.189),Vector3(73,2.477,0.205),Vector3(82,2.509,0.215)]
const RIM: Array[Vector3] = [Vector3(0,2.480,0),Vector3(60,2.485,0),Vector3(73,2.500,0),Vector3(86,2.522,0),
	Vector3(105,2.532,0),Vector3(130,2.548,0),Vector3(180,2.550,0)]
enum Piece { SHIRT, SHORTS, SKIN }
var shell: Shell
var bare_arm := PackedByteArray()

func dress(outfit: Outfit) -> void:
	# Bend below the shirt tail, so it stays with the pelvis when a thigh lifts.
	weights.hip_blend = Vector2(1.06,1.37)
	shell = Shell.new(source_points,triangles,2.7,ARM_TOP)
	var collar := shell.seam(collar_line,Vector3(0,2.21,0.30),Vector3(0,2.55,-0.20))
	shell.keep_marked(shell.flood(collar,func(p): return p.y<1.6))
	shell.split(ankle_line,shell.off_arm)
	shell.keep(func(p,on_arm): return on_arm or ankle_line(p)>0.0)
	shell.keep_largest()
	shell.split(waist_line,shell.off_arm)
	shell.split(hem_line,shell.off_arm)
	shell.connect_faces()
	shell.measure_thumbs()
	var cuffs := {}
	for side in [-1.0,1.0]:
		cuffs.merge(shell.seam(sleeve_line,Vector3(0.74*side,2.02,0.0),Vector3(0.48*side,1.80,0.0)))
	bare_arm = shell.flood(cuffs,func(p): return absf(p.x)>0.80 and p.y<1.6)
	var parts := PackedInt32Array()
	for i in range(0,shell.faces.size(),3):
		parts.append(part_of(i))
	shell.relax(shell.border(parts,func(_a,b,p): return b<0 and p.y>2.0),30)
	var sleeves := shell.border(parts,func(a,b,p): return b>=0 and a+b==Piece.SHIRT+Piece.SKIN and p.y>1.6)
	shell.relax(sleeves,30)
	shell.smooth(placket_end,12)
	var waist := shell.border(parts,func(a,b,p): return b>=0 and a+b==Piece.SHIRT+Piece.SHORTS and p.y>1.1)
	shell.relax(waist,30)
	var fitted := PackedVector3Array()
	for i in shell.points.size():
		fitted.append(settle(shell.points[i],shell.arm[i]!=0))
	var trunk := fitted.duplicate()
	for i in trunk.size():
		# The collar belongs to the neck. Never let it follow the head.
		trunk[i].y = minf(trunk[i].y,2.46)
	var field := shell.bind(weights,trunk,fitted,spread,30)
	shell.relax_weights(sleeves,field,40)
	for i in field.size():
		field[i] = Shell.steady(weights,fitted[i],field[i])
	drape(field,fitted)
	lead_hem(field,fitted)
	shell.relax_weights(waist,field,40)
	shell.points = fitted
	join_ankles(field)
	var before := shell.faces.size()
	shell.roll_edges(tuck_neckline,func(p): return p.y>1.0,field)
	for i in range(before,shell.faces.size(),3):
		parts.append(Piece.SHIRT)
	var pieces := shell.build(field,parts,Piece.size())
	outfit.shirt = pieces[Piece.SHIRT]
	outfit.shorts = pieces[Piece.SHORTS]
	outfit.limbs = pieces[Piece.SKIN]
	outfit.exposed_body = uncovered()

# Each line follows the crease under a sculpted edge, in source coordinates.
func sleeve_line(p: Vector3) -> float:
	# Dip under the arm, so cloth rather than skin stretches from the armpit.
	var x := absf(p.x)
	return p.y-1.856-0.63*(x-0.47)+0.065*(1.0-smoothstep(0.50,0.62,x))

func waist_line(p: Vector3) -> float:
	var x := absf(p.x)
	var front := 1.318+0.10*x+0.035*smoothstep(0.22,0.42,x)+0.05*(1.0-smoothstep(0.0,0.075,x))
	return p.y-lerpf(1.357+0.09*x,front,smoothstep(-0.05,0.10,p.z))

func hem_line(p: Vector3) -> float:
	return p.y-0.913-0.07*absf(p.x)

func ankle_line(p: Vector3) -> float:
	return p.y-ANKLE

func collar_line(p: Vector3) -> float:
	return Shell.neckline(p,CREASE,RIM)

# Let the front tail rest on a raised thigh instead of cutting into it.
func drape(field: Array[Dictionary], fitted: PackedVector3Array) -> void:
	for i in field.size():
		var p := fitted[i]
		if shell.arm[i] or p.y>1.62 or p.y<1.0 or p.z<0.0:
			continue
		var amount := 0.38*(1.0-smoothstep(1.38,1.62,p.y))*smoothstep(0.0,0.16,p.z)
		for joint in field[i]:
			field[i][joint] *= 1.0-amount
		# Share the centre between both thighs, or it stays behind as a point.
		var left := smoothstep(-0.22,0.22,p.x)
		for pair in [["LeftUpLeg",left],["RightUpLeg",1.0-left]]:
			var thigh := weights.bone_names.find(pair[0])
			field[i][thigh] = field[i].get(thigh,0.0)+amount*pair[1]

# A deep hip bend folds the front hem into the belly. Some knee influence
# carries it forward along the thigh.
func lead_hem(field: Array[Dictionary], fitted: PackedVector3Array) -> void:
	for i in field.size():
		var p := fitted[i]
		if shell.arm[i] or p.y>1.30 or p.y<0.66 or p.z<0.0:
			continue
		var side := "Left" if p.x>0 else "Right"
		var thigh := weights.bone_names.find(side+"UpLeg")
		var knee := weights.bone_names.find(side+"Leg")
		var moved: float = 0.35*field[i].get(thigh,0.0)*smoothstep(0.0,0.16,p.z)*(1.0-smoothstep(1.02,1.30,p.y))
		field[i][thigh] = field[i].get(thigh,0.0)-moved
		field[i][knee] = field[i].get(knee,0.0)+moved

# The sculpted notch under the last button reads as torn cloth from the side.
func placket_end(p: Vector3) -> float:
	if p.z<0.10:
		return 0.0
	return 0.5*(1.0-smoothstep(0.06,0.13,absf(p.x)))*(1.0-smoothstep(0.04,0.10,absf(p.y-1.34)))

func part_of(i: int) -> Piece:
	if bare_arm[i/3]:
		return Piece.SKIN
	var p := shell.center(i)
	if waist_line(p)>0.0:
		return Piece.SHIRT
	return Piece.SHORTS if hem_line(p)>0.0 else Piece.SKIN

func spread(p: Vector3, on_arm: bool) -> float:
	return 0.6*(smoothstep(1.64,1.78,p.y) if on_arm else smoothstep(1.315,1.435,p.y))

# Same overall fit as the approved shirt, so its print and buttons still line up.
func settle(p: Vector3, on_arm: bool) -> Vector3:
	var shoulder := smoothstep(1.75,2.25,p.y)
	var limb := 1.0-smoothstep(1.60,ARM_TOP,p.y) if on_arm else 0.0
	var calf := (1.0-smoothstep(0.42,1.10,p.y))*(1.0-limb)
	var reach := p.z+0.07*(1.0-smoothstep(1.35,ARM_TOP,p.y))
	p.x *= 1.01+0.07*shoulder
	p.x += signf(p.x)*0.022*calf
	p.z = lerpf((p.z-0.045)*(1.05+0.09*shoulder)+0.054-0.035*calf,reach,limb)
	var tail := (1.0-smoothstep(0.0,0.22,absf(p.y-1.33)))*smoothstep(0.0,0.12,p.z)*(1.0-limb)
	p.y += 0.085*smoothstep(0.90,1.32,p.y)+0.03*tail
	return p

# Ease the shins onto the Base15 surface and its weights above the bare feet.
func join_ankles(field: Array[Dictionary]) -> void:
	var skin := TriangleMesh.new()
	var original: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	var facets := PackedVector3Array()
	for index in body[Mesh.ARRAY_INDEX]:
		facets.append(original[index])
	skin.create_from_faces(facets)
	var directions: PackedVector3Array = body[Mesh.ARRAY_NORMAL]
	var near := PackedInt32Array()
	for i in original.size():
		if original[i].y<0.85:
			near.append(i)
	for i in shell.points.size():
		var p := shell.points[i]
		if shell.arm[i] or p.y>0.66 or p.y<ANKLE-0.01:
			continue
		var amount := 1.0-smoothstep(ANKLE+0.02,0.66,p.y)
		var axis := shin_axis(p)
		var ray := (p-axis).normalized()
		var hit := skin.intersect_segment(axis+ray*0.30,axis)
		assert(not hit.is_empty(),"Missing Base15 shin")
		shell.points[i] = p.lerp(hit.position+ray*0.004,amount)
		var w := {}
		var total := 0.0
		var normal := Vector3.ZERO
		for j in near:
			var d := original[j].distance_squared_to(shell.points[i])
			if d>0.01 or original[j].x*p.x<0:
				continue
			var influence := exp(-d/0.0007)
			normal += directions[j]*influence
			for k in range(j*4,j*4+4):
				var joint: int = body[Mesh.ARRAY_BONES][k]
				w[joint] = w.get(joint,0.0)+influence*body[Mesh.ARRAY_WEIGHTS][k]
				total += influence*body[Mesh.ARRAY_WEIGHTS][k]
		assert(total>0.0)
		shell.joined[i] = [normal.normalized(),amount]
		var mixed := {}
		for joint in field[i]:
			mixed[joint] = field[i][joint]*(1.0-amount)
		for joint in w:
			mixed[joint] = mixed.get(joint,0.0)+w[joint]/total*amount
		field[i] = mixed

func shin_axis(p: Vector3) -> Vector3:
	return Vector3(signf(p.x)*lerpf(0.36,0.315,smoothstep(0.30,0.86,p.y)),p.y,-0.018)

func tuck_neckline(p: Vector3) -> Vector3:
	return Vector3(p.x*0.80,p.y-0.03,0.02+(p.z-0.02)*0.80)

func uncovered() -> ArrayMesh:
	super.uncovered()
	var vertices: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = body[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0,index.size(),3):
		var p := vertices[index[i]]
		if p.y>1.0 and Shell.under_collar(p,vertices[index[i+1]],vertices[index[i+2]]):
			continue
		# Follow the open neckline. Skin deeper under the print would show through.
		var middle := (p+vertices[index[i+1]]+vertices[index[i+2]])/3.0
		# Stay below the jaw, which is wider than the collar.
		var opening := minf(2.50,2.25+1.2*absf(middle.x)) if middle.z>0.05 else 2.50
		if p.y<0.47 or middle.y>opening:
			kept.append_array(index.slice(i,i+3))
	for i in vertices.size():
		var p := vertices[i]
		if p.y<0.60:
			vertices[i] = p.lerp(shin_axis(p),0.08*smoothstep(0.40,0.46,p.y))
		elif p.z>0.10 and p.y<2.55:
			vertices[i].z -= 0.02-0.014*smoothstep(2.24,2.38,p.y)
		vertices[i] = Shell.sink_slope(vertices[i])
	body[Mesh.ARRAY_VERTEX] = vertices
	body[Mesh.ARRAY_INDEX] = kept
	return finish(body,Color("e89868"))
