extends RefCounted
## Rounded foliage with baked color gradients. Each complete planting is one surface.
static var cache := {}
static var material: StandardMaterial3D
var st := SurfaceTool.new()
var rng := RandomNumberGenerator.new()
var sphere: Array

static func mesh(kind: String) -> ArrayMesh:
	if not cache.has(kind):
		var builder = new()
		cache[kind] = builder.build(kind)
	return cache[kind]

func build(kind: String) -> ArrayMesh:
	if not material:
		material = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 0.86
	var unit := SphereMesh.new()
	unit.radial_segments = 8 if kind == "tree" else 6
	unit.rings = 4 if kind == "tree" else 2
	sphere = unit.get_mesh_arrays()
	rng.seed = kind.hash()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == "tree":
		tree()
	elif kind == "citrus":
		cluster(Vector3.UP*0.88,0.56,Color("387329"))
		cluster(Vector3.UP*1.18,0.41,Color("629427"))
		for i in 18:
			var ring := Basis(Vector3.UP,i*2.4)
			var pos := Vector3(0.57-0.09*(i%3),0.91+(i%3)*0.18,0)
			oval(ring*pos,Vector3.ONE*0.16,Color("ff9815"))
	else:
		shrub(kind)
	st.index()
	st.set_material(material)
	return st.commit()

func oval(center: Vector3, size: Vector3, color: Color, rotation := Basis.IDENTITY) -> void:
	var points: PackedVector3Array = sphere[Mesh.ARRAY_VERTEX]
	for i in sphere[Mesh.ARRAY_INDEX]:
		var p := points[i]
		st.set_color(color.darkened(0.32*(0.5-p.y)))
		st.set_normal(rotation*(p/size).normalized())
		st.add_vertex(center+rotation*(p*size))

func cluster(center: Vector3, radius: float, tone: Color) -> void:
	oval(center,Vector3(1.85,1.42,1.85)*radius,tone.darkened(0.18))
	for i in 24:
		var angle := i*2.4
		var h := (i+0.5)/24.0
		var axis := Basis(Vector3.UP,angle)
		var offset := Vector3(sqrt(1.0-h*h)*0.77,h*0.60,0)
		var tilt := Basis(Vector3.BACK,h*1.3-0.42)
		var shade := tone.lerp(Color("b7d638"),rng.randf_range(0.0,0.35)*h)
		oval(center+axis*offset*radius,Vector3(0.94,0.33,0.53)*radius,shade,axis*tilt)

func shrub(kind: String) -> void:
	var petals := Color("ff5130") if kind=="coral" else Color("ffbf13")
	for i in 3:
		var center := Vector3((i-1)*0.5,0.14,0.09 if i==1 else -0.07)
		var radius := 0.42 if i==1 else 0.33
		oval(center*Vector3(1,0,1),Vector3(2.2,0.14,2.0)*radius,Color("345626"))
		cluster(center,radius,Color("538e27") if i==1 else Color("397529"))
		for j in 3:
			var angle := j*TAU/3.0+i
			var flower := center+Vector3(cos(angle)*0.55,0.79,sin(angle)*0.55)*radius
			for k in 5:
				var spin := Basis(Vector3.UP,k*TAU/5.0)
				oval(flower+spin*Vector3(0.067,0,0),Vector3(0.13,0.07,0.092),petals,spin)
			oval(flower+Vector3.UP*0.036,Vector3(0.083,0.053,0.083),Color("fff2a2"))

func tree() -> void:
	for i in 8:
		var root := Basis(Vector3.UP,i*TAU/8.0)
		oval(root*Vector3(0.27,0.18,0),Vector3(0.74,0.28,0.25),Color("72432b"),root*Basis(Vector3.BACK,-0.42))
	oval(Vector3(0,1.05,0),Vector3(0.61,3.2,0.55),Color("815035"))
	for i in 7:
		var spin := Basis(Vector3.UP,i*TAU/7.0)
		var offset := spin*Vector3(1.22,0,0)
		var h := rng.randf_range(2.44,3.12)
		oval(offset*0.48+Vector3.UP*(h-0.72),Vector3(2.37,0.30,0.32),Color("855436"),spin*Basis(Vector3.BACK,0.84))
		cluster(offset+Vector3.UP*h,1.04,Color("498627").lerp(Color("85ae23"),rng.randf()))
	cluster(Vector3.UP*3.58,1.42,Color("77aa29"))
