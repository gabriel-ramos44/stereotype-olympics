extends "res://tools/characters/long.gd"
## Long sleeves. Keep the donor collar, sleeves, cuffs and hands as one surface.
## Base15 provides only the head and neck. Profiles set the limits below in
## source coordinates and override the lines that follow their own garment.
const Shell = preload("res://tools/base15_shell.gd")
enum Piece { SHIRT, PANTS, SHOES, HANDS }
var shell: Shell
## Height of the armpit and of the last donor faces worth reading.
var arm_top := 1.93
var ceiling := 2.72
## Where the collar meets the neck, as [angle from the front, height, radius].
var crease: Array[Vector3] = []
## Top of the collar, as [angle from the front, height, unused].
var rim: Array[Vector3] = []
## Points on that same line at the front and at the nape.
var collar_front := Vector3.ZERO
var collar_back := Vector3.ZERO

func dress(outfit: Outfit) -> void:
	shell = Shell.new(source_points,triangles,ceiling,arm_top)
	shell.keep_marked(shell.flood(shell.seam(collar_line,collar_front,collar_back),func(p): return p.y<1.6))
	shell.keep_largest()
	shell.split(cuff_line,shell.on_arm)
	shell.connect_faces()
	shell.measure_thumbs()
	shell.relax(shell.border([],func(_a,b,p): return b<0 and p.y>2.2),30)
	var trunk := PackedVector3Array()
	for p in shell.points:
		var q := settle(p,false)
		# The collar belongs to the neck. Never let it follow the head.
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

# Last change to the fitted points and weights, before the collar is rolled.
func adjust(_field: Array[Dictionary], _parts: PackedInt32Array) -> void:
	pass

func part_of(center: Vector3, on_arm: bool) -> int:
	if on_arm:
		return Piece.SHIRT if cuff_line(center)>0.0 else Piece.HANDS
	return Piece.SHIRT if center.y>waist_cut else (Piece.PANTS if center.y>shoe_cut else Piece.SHOES)

func collar_line(p: Vector3) -> float:
	return Shell.neckline(p,crease,rim)

func tuck_collar(p: Vector3) -> Vector3:
	return Vector3(p.x*0.80,p.y-0.03,0.02+(p.z-0.02)*0.80)

# Positive on the sleeve. Follow the crease under the sculpted cuff.
func cuff_line(_p: Vector3) -> float:
	assert(false,"Missing cuff line")
	return 0.0

# Smoothing strength of the weights around the shoulder and armpit.
func spread(p: Vector3, on_arm: bool) -> float:
	return 0.6*(smoothstep(1.72,1.86,p.y) if on_arm else smoothstep(1.40,1.52,p.y))

# Fit the donor to the rig. Trunk and arm need the same result at the armpit.
func settle(p: Vector3, _on_arm: bool) -> Vector3:
	return p

func tuck_neck() -> void:
	var vertices: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var p := vertices[i]
		if p.z>0 and p.y>2.10 and p.y<2.57:
			p.z *= 0.72+0.28*smoothstep(2.37,2.50,p.y)
			vertices[i] = p
	body[Mesh.ARRAY_VERTEX] = vertices

# Only the head and neck still come from Base15.
func uncovered() -> ArrayMesh:
	super.uncovered()
	var kept := PackedInt32Array()
	var index: PackedInt32Array = body[Mesh.ARRAY_INDEX]
	var vertices: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for i in range(0,index.size(),3):
		var p := vertices[index[i]]
		if Shell.under_collar(p,vertices[index[i+1]],vertices[index[i+2]]):
			continue
		if neck_skin(p):
			kept.append_array(index.slice(i,i+3))
	for i in vertices.size():
		vertices[i] = Shell.sink_slope(vertices[i])
	body[Mesh.ARRAY_VERTEX] = vertices
	body[Mesh.ARRAY_INDEX] = kept
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,body)
	return mesh

func neck_skin(p: Vector3) -> bool:
	return p.y>2.5 or (p.y>2.36 and absf(p.x)<0.24)
