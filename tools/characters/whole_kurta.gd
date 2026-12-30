extends "res://tools/characters/whole_shirt.gd"
## Long open jacket over draped trousers, with a raised gold trim on the chest.

# Creases under the sculpted edges, as [angle around the limb, height].
const CUFF: Array[Vector2] = [Vector2(-180,1.475),Vector2(-140,1.476),Vector2(-100,1.476),Vector2(-80,1.533),
	Vector2(-60,1.564),Vector2(-40,1.569),Vector2(-20,1.579),Vector2(80,1.579),Vector2(100,1.565),
	Vector2(120,1.557),Vector2(140,1.536),Vector2(160,1.497),Vector2(180,1.475)]
const SHOE: Array[Vector2] = [Vector2(-180,0.286),Vector2(-140,0.286),Vector2(-110,0.270),Vector2(-60,0.265),
	Vector2(-40,0.280),Vector2(-20,0.318),Vector2(20,0.316),Vector2(40,0.299),Vector2(60,0.270),
	Vector2(80,0.258),Vector2(120,0.274),Vector2(180,0.286)]
# Sculpted chest trim on the fitted cloth, as [height, inner edge, outer edge].
const TRIM: Array[Vector3] = [Vector3(2.040,0,0),Vector3(2.060,0,0.060),Vector3(2.100,0,0.135),Vector3(2.150,0,0.168),
	Vector3(2.175,0,0.183),Vector3(2.200,0.022,0.195),Vector3(2.250,0.046,0.212),Vector3(2.300,0.078,0.244),
	Vector3(2.350,0.104,0.262),Vector3(2.400,0.128,0.274),Vector3(2.450,0.140,0.285)]

func _init() -> void:
	arm_top = 1.87
	crease = [Vector3(0,2.388,0.170),Vector3(10,2.425,0.167),Vector3(20,2.455,0.169),Vector3(30,2.477,0.168),
		Vector3(45,2.495,0.175),Vector3(60,2.515,0.185),Vector3(75,2.527,0.197),Vector3(90,2.540,0.206)]
	rim = [Vector3(0,2.520,0),Vector3(45,2.525,0),Vector3(75,2.540,0),Vector3(90,2.548,0),
		Vector3(110,2.554,0),Vector3(180,2.554,0)]
	collar_front = Vector3(0,2.385,0.195)
	collar_back = Vector3(0,2.554,-0.174)

func dress(outfit: Outfit) -> void:
	# The long hem should follow the pelvis rather than either thigh.
	weights.hip_blend = Vector2(0.98,1.255)
	super.dress(outfit)
	outfit.accessories.append(embroidery(outfit.shirt))

# Open the collar sideways, where the Base15 neck is wider than the donor neck.
func settle(p: Vector3, on_arm: bool) -> Vector3:
	var collar := smoothstep(2.38,2.47,p.y)*(1.0-smoothstep(0.27,0.36,absf(p.x)))
	var q := super.settle(p,on_arm)
	q.x += signf(p.x)*0.018*collar*smoothstep(0.08,0.20,absf(p.x))
	return q

func tuck_neck() -> void:
	super.tuck_neck()
	var vertices: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var p := vertices[i]
		var inset := 0.07*smoothstep(2.44,2.51,p.y)*(1.0-smoothstep(2.575,2.63,p.y))
		vertices[i].x *= 1.0-inset
		if p.z<0.0:
			vertices[i].z *= 1.0-inset
	body[Mesh.ARRAY_VERTEX] = vertices

static func around(curve: Array[Vector2], x: float, z: float) -> float:
	var angle := rad_to_deg(atan2(x,z))
	for i in range(1,curve.size()):
		if angle<=curve[i].x:
			return lerpf(curve[i-1].y,curve[i].y,inverse_lerp(curve[i-1].x,curve[i].x,angle))
	return curve[-1].y

# The fit keeps this height, so the painter shares the line.
static func above_cuff(p: Vector3) -> float:
	return p.y-around(CUFF,absf(p.x)-0.83,p.z-0.15)

func cuff_line(p: Vector3) -> float:
	return above_cuff(p)

# The next two lines guide seams on the fitted surface.
func shoe_line(p: Vector3) -> float:
	return p.y-around(SHOE,absf(p.x)-0.399,p.z+0.060)

func hem_line(p: Vector3) -> float:
	var x := absf(p.x)
	var front := maxf(1.262+0.05*smoothstep(0.24,0.42,x),1.358-1.7*x)
	return p.y-lerpf(1.300+0.03*(1.0-smoothstep(0.05,0.15,x)),front,smoothstep(0.0,0.10,p.z))

func part_of(center: Vector3, on_arm: bool) -> int:
	return super.part_of(center,true) if on_arm else Piece.SHIRT

# Materials below the jacket meet along sculpted creases rather than a height.
func adjust(field: Array[Dictionary], parts: PackedInt32Array) -> void:
	var hem := shell.seam(hem_line,Vector3(0,1.358,0.389),Vector3(0,1.335,-0.304))
	mark(parts,shell.flood(hem,func(p): return p.y<0.9 and absf(p.x)<0.55),Piece.PANTS)
	var ankles := {}
	for side in [-1.0,1.0]:
		ankles.merge(shell.seam(shoe_line,Vector3(0.399*side,0.32,0.115),Vector3(0.399*side,0.286,-0.205)))
	mark(parts,shell.flood(ankles,func(p): return p.y<0.12),Piece.SHOES)
	for pair in [Piece.SHIRT+Piece.PANTS,Piece.PANTS+Piece.SHOES]:
		var line := shell.border(parts,func(a,b,p): return b>=0 and a+b==pair and p.y<1.45)
		shell.relax(line,12)
		shell.relax_weights(line,field,12)
	shell.smooth(trim_edge,10)
	share_crotch(field)

# The shared field switches thighs at the centre, which tears loose trousers.
func share_crotch(field: Array[Dictionary]) -> void:
	var left := weights.bone_names.find("LeftUpLeg")
	var right := weights.bone_names.find("RightUpLeg")
	for i in field.size():
		var p := shell.points[i]
		if shell.arm[i] or field[i].is_empty() or absf(p.x)>0.10 or p.y<1.0 or p.y>1.45:
			continue
		var total: float = field[i].get(left,0.0)+field[i].get(right,0.0)
		var side := lerpf(1.0 if p.x>0.0 else 0.0,smoothstep(-0.10,0.10,p.x),smoothstep(1.0,1.08,p.y))
		field[i][left] = total*side
		field[i][right] = total*(1.0-side)

# The scan left torn scallops along the outer edge of the trim.
func trim_edge(p: Vector3) -> float:
	if p.z<0.10 or p.y<2.03 or p.y>2.47:
		return 0.0
	return 0.5*(1.0-smoothstep(0.012,0.040,absf(absf(p.x)-Shell.sample(TRIM,p.y).z)))

func mark(parts: PackedInt32Array, marks: PackedByteArray, piece: Piece) -> void:
	for i in marks.size():
		if marks[i]:
			parts[i] = piece

# Project the raised leaves onto the cloth and take the weights under each point.
func embroidery(shirt: ArrayMesh) -> ArrayMesh:
	var cloth := shirt.surface_get_arrays(0)
	var surface := shirt.generate_triangle_mesh()
	var points := PackedVector3Array()
	var joints := PackedInt32Array()
	var amounts := PackedFloat32Array()
	var index := PackedInt32Array()
	for s in [-1.0,1.0]:
		for leaf in 7:
			var base := 2.080+leaf*0.050
			for row in 7:
				var t := row/6.0
				var width := sin(PI*t)*0.028+0.001
				var edge := Shell.sample(TRIM,base+t*0.072)
				for j in 5:
					var u := (j-2)*0.5
					var y := base+t*0.072+u*width*0.85
					var x: float = s*(lerpf(edge.y,edge.z,0.24+0.52*t)-u*width*0.53)
					var hit := surface.intersect_segment(Vector3(x,y,0.6),Vector3(x,y,0))
					assert(not hit.is_empty())
					bind_under(cloth,hit,joints,amounts)
					points.append(hit.position+Vector3(0,0,0.006+0.017*sin(PI*t)*(1.0-absf(u))))
					if row>0 and j>0:
						var n := points.size()-1
						var face := [n-6,n-5,n-1,n-1,n-5,n]
						if s<0: face.reverse()
						index.append_array(face)
	var st := SurfaceTool.new()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_BONES] = joints
	data[Mesh.ARRAY_WEIGHTS] = amounts
	data[Mesh.ARRAY_INDEX] = index
	st.create_from_arrays(data)
	st.generate_normals()
	return st.commit()

func bind_under(cloth: Array, hit: Dictionary, joints: PackedInt32Array, amounts: PackedFloat32Array) -> void:
	var ids: PackedInt32Array = cloth[Mesh.ARRAY_INDEX].slice(hit.face_index*3,hit.face_index*3+3)
	var places: PackedVector3Array = cloth[Mesh.ARRAY_VERTEX]
	var share := Geometry3D.get_triangle_barycentric_coords(hit.position,places[ids[0]],places[ids[1]],places[ids[2]])
	var w := {}
	for k in 3:
		for j in range(ids[k]*4,ids[k]*4+4):
			var joint: int = cloth[Mesh.ARRAY_BONES][j]
			w[joint] = w.get(joint,0.0)+share[k]*cloth[Mesh.ARRAY_WEIGHTS][j]
	var keys := w.keys()
	keys.sort_custom(func(a,b): return w[a]>w[b])
	var total := 0.0
	for k in mini(4,keys.size()):
		total += w[keys[k]]
	for k in 4:
		joints.append(keys[k] if k<keys.size() else 0)
		amounts.append(w[keys[k]]/total if k<keys.size() else 0.0)
