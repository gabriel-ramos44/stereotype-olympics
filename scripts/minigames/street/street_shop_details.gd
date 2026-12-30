extends RefCounted
## Static shop details in facade-local space, grouped by shape across the row.
const CREAM := Color("ffdfac")
const JADE := Color("197665")
const CORAL := Color("e44935")
const WOOD := Color("a56135")
const GOLD := Color("ffb520")
const PINK := Color("ed3975")
static var shapes := {}
static var paint: StandardMaterial3D
var groups := {}

func _init() -> void:
	if paint:
		return
	paint = StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.84
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var round_shape := SphereMesh.new()
	round_shape.radial_segments = 8
	round_shape.rings = 4
	shapes = {"box":BoxMesh.new(), "round":round_shape}
	var triangle := SurfaceTool.new()
	triangle.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(-0.5,0,0),Vector3(0.5,0,0),Vector3(0,-1,0)]:
		triangle.set_normal(Vector3.BACK)
		triangle.add_vertex(v)
	shapes["triangle"] = triangle.commit()

func piece(at: Vector3, size: Vector3, color: Color, kind := "box", rotation := Basis.IDENTITY) -> void:
	if not groups.has(kind):
		groups[kind] = []
	groups[kind].append([Transform3D(rotation*Basis.from_scale(size),at),color])

func flush(parent: Node3D) -> void:
	for kind in groups:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = shapes[kind]
		batch.instance_count = groups[kind].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,groups[kind][i][0])
			batch.set_instance_color(i,groups[kind][i][1])
		var node := MultiMeshInstance3D.new()
		node.name = "Details_"+kind
		node.multimesh = batch
		node.material_override = paint
		if kind == "triangle":
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
	groups.clear()

func tiled_roof(at: Vector3) -> void:
	var clay := Color("bc5031")
	for side in [-1,1]:
		var slope := Basis(Vector3.RIGHT,side*0.29)
		var center := at+Vector3(0,0.32,side*0.92)
		piece(center,Vector3(2.78,0.12,1.98),clay,"box",slope)
		for i in 14:
			var rib := center+slope*Vector3((i-6.5)*0.2,0.085,0)
			piece(rib,Vector3(0.095,0.08,1.98),Color("db7042"),"box",slope)
	piece(at+Vector3.UP*0.68,Vector3(2.9,0.14,0.22),Color("e48753"))

func canopy(at: Vector3, width: float, color: Color, striped := false) -> void:
	var n := roundi(width/0.34)
	var w := width/n
	for i in n:
		var tone := color
		if i%2==1:
			tone = CREAM if striped else color.lightened(0.065)
		var p := at+Vector3((i+0.5)*w-width/2,0,0)
		piece(p,Vector3(w+0.002,0.09,1.28),tone,"box",Basis(Vector3.RIGHT,0.29))
		piece(p+Vector3(0,-0.23,0.61),Vector3(w,0.16,0.065),tone)
		piece(p+Vector3(0,-0.29,0.61),Vector3(w,0.19,0.08),tone,"round")
	piece(at+Vector3(0,0.20,-0.61),Vector3(width+0.08,0.12,0.11),CREAM)

func produce(at: Vector3, offset: int) -> void:
	var colors := [Color("77ac24"),Color("ff8620"),Color("df3445"),GOLD,Color("33874f")]
	for tray in 3:
		var p := at+Vector3((tray-1)*0.755,0,0)
		var color: Color = colors[posmod(tray+offset,colors.size())]
		piece(p,Vector3(0.73,0.14,0.76),WOOD)
		for side in [-1,1]:
			piece(p+Vector3(0,0.09,side*0.37),Vector3(0.74,0.13,0.05),Color("d79148"))
			piece(p+Vector3(side*0.35,0.10,0),Vector3(0.05,0.16,0.72),WOOD)
		for i in 13:
			var n := 3 if i<9 else 2
			var k := i if i<9 else i-9
			var pos := Vector3((k%n-(n-1)*0.5)*0.22,0.18 if i<9 else 0.325,(floorf(float(k)/n)-(n-1)*0.5)*0.22)
			piece(p+pos,Vector3(0.218,0.24,0.218),color.darkened(0.065*(i%3)),"round")
		for slat in 3:
			piece(p+Vector3(0,-0.25-0.26*slat,0.47),Vector3(0.72,0.21,0.045),WOOD.lightened(0.08*slat))

func planter(p: Vector3, color: Color) -> void:
	piece(p,Vector3(1.38,0.27,0.40),Color("af5231"))
	piece(p+Vector3.UP*0.12,Vector3(1.46,0.085,0.455),Color("e58b50"))
	for i in 8:
		var leaf := p+Vector3((i-3.5)*0.18,0.24+0.08*sin(i*2.2),0.12)
		piece(leaf,Vector3(0.46,0.42,0.48),Color("45812d") if i%2 else Color("74a72b"),"round")
		for j in 3:
			piece(leaf+Vector3(0.12*(j-1),0.16*sin(i+j),0.205),Vector3.ONE*0.185,color.lightened(j*0.095),"round")

func festoon(z: float, height: float) -> void:
	var last := Vector3(-4.9,height,z)
	for i in 19:
		var t := (i+1)/19.0
		var next := Vector3(lerpf(-4.9,4.9,t),height-0.8*sin(PI*t),z)
		var angle := Basis(Vector3.BACK,atan2(next.y-last.y,next.x-last.x))
		var center := (next+last)*0.5
		piece(center,Vector3(last.distance_to(next)+0.01,0.027,0.027),CREAM,"box",angle)
		piece(center,Vector3(0.39,0.49,1),[CORAL,GOLD,JADE,PINK,CREAM][i%5],"triangle",angle*Basis(Vector3.RIGHT,-0.32))
		last = next

func flag(p: Vector3) -> void:
	piece(p+Vector3(-0.46,0.11,0),Vector3(0.045,1.32,0.045),WOOD)
	piece(p,Vector3(0.9,0.64,0.035),Color("df2125"))
	for i in 5:
		var angle := Basis(Vector3.BACK,TAU*i/5)
		piece(p+Vector3.BACK*0.024+angle*Vector3.DOWN*0.075,Vector3(0.22,0.30,1),Color("ffdd28"),"triangle",angle*Basis(Vector3.BACK,PI))
