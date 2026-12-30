extends "res://tools/characters/whole_long.gd"
## Fitted blouse with a rounded collar and a flared hem over trousers.
## Bottom of the blouse, as [angle from the front, height, unused].
const HEM: Array[Vector3] = [Vector3(0,1.485,0),Vector3(24,1.490,0),Vector3(44,1.510,0),Vector3(57,1.550,0),
	Vector3(76,1.596,0),Vector3(90,1.611,0),Vector3(112,1.596,0),Vector3(125,1.580,0),
	Vector3(139,1.550,0),Vector3(160,1.536,0),Vector3(180,1.540,0)]
## Lower edge of the sculpted collar, as [angle from the front, height, unused].
const LEAF: Array[Vector3] = [Vector3(0,2.432,0),Vector3(6,2.425,0),Vector3(10,2.392,0),Vector3(15,2.364,0),
	Vector3(22,2.346,0),Vector3(30,2.341,0),Vector3(38,2.352,0),Vector3(46,2.375,0),Vector3(54,2.398,0),
	Vector3(62,2.415,0),Vector3(70,2.436,0),Vector3(80,2.447,0),Vector3(90,2.451,0),Vector3(105,2.461,0),
	Vector3(120,2.462,0),Vector3(140,2.447,0),Vector3(180,2.432,0)]
var blouse := PackedByteArray()
var shoes := PackedByteArray()

func _init() -> void:
	arm_top = 1.81
	crease = [Vector3(0,2.425,0.180),Vector3(16,2.446,0.173),Vector3(24,2.463,0.167),Vector3(35,2.493,0.159),
		Vector3(43,2.509,0.157),Vector3(51,2.524,0.158),Vector3(69,2.545,0.176)]
	rim = [Vector3(0,2.520,0),Vector3(50,2.540,0),Vector3(69,2.552,0),Vector3(90,2.556,0),
		Vector3(105,2.560,0),Vector3(130,2.570,0),Vector3(180,2.572,0)]
	collar_front = Vector3(0,2.425,0.21)
	collar_back = Vector3(0,2.57,-0.10)

func dress(outfit: Outfit) -> void:
	shell = Shell.new(source_points,triangles,ceiling,arm_top)
	shell.keep_marked(shell.flood(shell.seam(collar_line,collar_front,collar_back),func(p): return p.y<1.3))
	shell.keep_largest()
	shell.split(cuff_line,shell.on_arm)
	shell.connect_faces()
	shell.measure_thumbs()
	var hem := shell.seam(hem_line,Vector3(0,1.485,0.38),Vector3(0,1.54,-0.20))
	blouse = shell.flood(hem,func(p): return p.y>2.0)
	var ankles := {}
	for side in [-1.0,1.0]:
		ankles.merge(shell.seam(ankle_line,Vector3(0.32*side,0.24,0.275),Vector3(0.31*side,0.20,-0.116)))
	shoes = shell.flood(ankles,func(p): return p.y<0.05)
	var parts := PackedInt32Array()
	for i in range(0,shell.faces.size(),3):
		parts.append(piece_of(i))
	shell.relax(shell.border(parts,func(_a,b,p): return b<0 and p.y>2.2),12)
	shell.relax(shell.border(parts,func(a,b,_p): return b>=0 and mini(a,b)<=Piece.PANTS and maxi(a,b) in [Piece.PANTS,Piece.SHOES]),12)
	shell.smooth(armpit,10)
	var leaf := shell.seam(leaf_line,Vector3(0,2.432,0.275),Vector3(0,2.432,-0.13))
	var fitted := PackedVector3Array()
	for i in shell.points.size():
		fitted.append(settle(shell.points[i],shell.arm[i]!=0))
	var trunk := fitted.duplicate()
	for i in trunk.size():
		# The collar belongs to the neck. Never let it follow the head.
		trunk[i].y = minf(trunk[i].y,2.46)
	var field := shell.bind(weights,trunk,fitted,spread,45)
	for i in field.size():
		field[i] = Shell.steady(weights,fitted[i],field[i])
	ease_collar(fitted,field)
	shell.points = fitted
	raise_leaves(leaf)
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

func piece_of(i: int) -> Piece:
	var p := shell.center(i)
	if shell.on_arm(shell.faces[i],shell.faces[i+1],shell.faces[i+2]):
		return Piece.SHIRT if cuff_line(p)>0.0 else Piece.HANDS
	if blouse[i/3]:
		return Piece.SHIRT
	return Piece.SHOES if shoes[i/3] else Piece.PANTS

func cuff_line(p: Vector3) -> float:
	return p.y-1.545-0.34*(absf(p.x)-0.80)-0.42*(p.z-0.18)

func ankle_line(p: Vector3) -> float:
	return p.y-0.216-0.08*(p.z-0.05)

func hem_line(p: Vector3) -> float:
	return p.y-Shell.sample(HEM,rad_to_deg(atan2(absf(p.x),p.z-0.08))).y

func leaf_line(p: Vector3) -> float:
	return p.y-Shell.sample(LEAF,rad_to_deg(atan2(absf(p.x),p.z-0.03))).y

# The collar stays with the chest while the sleeve beside it moves. Spread that
# change, or the triangles between them flip when the arm swings back.
func ease_collar(fitted: PackedVector3Array, field: Array[Dictionary]) -> void:
	for step in 16:
		var next: Array[Dictionary] = field.duplicate()
		for i in fitted.size():
			var x := absf(fitted[i].x)
			var amount := 0.6*smoothstep(2.44,2.48,fitted[i].y)*smoothstep(0.22,0.27,x)*(1.0-smoothstep(0.37,0.42,x))
			if amount>0.0 and not shell.neighbors[i].is_empty():
				next[i] = Shell.mix_weights(field,i,shell.neighbors[i],amount)
		field.assign(next)

# Lift the sculpted leaves off the blouse along their lower edge, and sink the
# cloth right under it. Both fade before the neckline and the shoulders.
func raise_leaves(leaf: Dictionary) -> void:
	var edge := {}
	for key: Vector2i in leaf:
		for pair in [[key.x,key.y],[key.y,key.x]]:
			if not edge.has(pair[0]):
				edge[pair[0]] = []
			edge[pair[0]].append(pair[1])
	for step in 6:
		var next := {}
		for i in edge:
			if edge[i].size()==2 and shell.points[i].z>0.02:
				next[i] = shell.points[i].lerp((shell.points[edge[i][0]]+shell.points[edge[i][1]])*0.5,0.5)
		for i in next:
			shell.points[i] = next[i]
	var above := shell.flood(leaf,func(p): return p.y<2.0)
	var normals := PackedVector3Array()
	normals.resize(shell.points.size())
	var collar := {}
	for i in range(0,shell.faces.size(),3):
		var n := shell.facing(i)
		for k in 3:
			normals[shell.faces[i+k]] += n
			if not above[i/3]:
				collar[shell.faces[i+k]] = true
	var distance := {}
	var queue: Array[int] = []
	for i in edge:
		distance[i] = 0.0
		queue.append(i)
	while not queue.is_empty():
		var i: int = queue.pop_front()
		for j in shell.neighbors[i]:
			var d: float = distance[i]+shell.points[i].distance_to(shell.points[j])
			if d<0.14 and d<distance.get(j,INF)-0.00001:
				distance[j] = d
				queue.append(j)
	var moved := shell.points.duplicate()
	for i in distance:
		var p := shell.points[i]
		var n := normals[i]
		for j in shell.neighbors[i]:
			n += normals[j]
		var front := smoothstep(0.0,0.10,p.z)
		var lift := 0.024*(1.0-smoothstep(0.045,0.13,distance[i])) if collar.has(i) else -0.007*(1.0-smoothstep(0.015,0.045,distance[i]))
		moved[i] += n.normalized()*lift*front
	shell.points = moved

# Small folds under the arm turn into spikes when it rises.
func armpit(p: Vector3) -> float:
	var x := absf(p.x)
	return 0.5*smoothstep(0.36,0.43,x)*(1.0-smoothstep(0.56,0.66,x))*smoothstep(1.62,1.74,p.y)*(1.0-smoothstep(1.98,2.12,p.y))

func spread(p: Vector3, on_arm: bool) -> float:
	return 0.6*(smoothstep(1.62,1.76,p.y) if on_arm else smoothstep(1.40,1.52,p.y))

# The donor is narrower than the rig. Move the arms out as a whole and leave the
# bust, waist and hips at their own width.
func settle(p: Vector3, on_arm: bool) -> Vector3:
	var x := absf(p.x)
	var side := signf(p.x)
	var top := smoothstep(1.60,arm_top,p.y)
	var lateral := smoothstep(0.34,0.56,x)
	lateral = lerpf(1.0,lateral,top) if on_arm else lateral*top
	var shift := -0.075+0.02*smoothstep(1.5,1.9,p.y)+0.03*lateral
	if on_arm:
		shift = lerpf(0.0,shift,top)
	else:
		var calf := 1.0-smoothstep(0.42,1.24,p.y)
		p.x += side*0.045*calf
		shift -= 0.02*calf
	var front := smoothstep(-0.05,0.20,p.z)*(1.0-smoothstep(0.24,0.46,x))
	var drop := 0.055*front*smoothstep(1.95,2.42,p.y)
	# Open the slim donor neck around the Base15 neck. Push the collar outward
	# instead of scaling it, so the leaves keep their thickness.
	var flat := Vector2(p.x,p.z-0.03)
	var away := flat.normalized()
	var push := (0.12-0.06*smoothstep(0.2,1.0,away.y))*smoothstep(2.28,2.46,p.y)*(1.0-smoothstep(0.24,0.50,flat.length()))
	p.x += side*0.065*lateral+away.x*push
	p.z += shift+away.y*push
	p.y += 0.04*smoothstep(1.94,2.34,p.y)-drop
	return p
