extends "res://tools/base15_textures.gd"
const BRASS := Color("f1b74d")
const BUTTON := Color("e8b65c")
const BUTTONS := [1.774,2.022,2.258]

func apply(outfit: Appearance, base: Array) -> void:
	skin_color = Color("ffb27e")
	var identity := preload("res://scripts/characters/face_identity.gd").new()
	identity.brow_color = Color("944221")
	var freckles: Array[String] = []
	for x in [21,27,35,41,91,98,105,112]:
		freckles.append('<circle cx="%d" cy="%d" r="1.65" fill="#a74925" opacity="0.72"/>' % [x,54+x%9])
	identity.markings = preload("res://tools/base15_faces.gd").atlas(["".join(freckles)])
	bake_skin(outfit,base,identity)
	outfit.shirt = garment(outfit.shirt,"shirt",1024)
	outfit.shorts = garment(outfit.shorts,"pants",1024)
	outfit.footwear = garment(outfit.footwear,"boots",512,Finish.LEATHER)
	bake_limbs(outfit,512)

# The painted trims follow the sculpted belt, buckle, pockets, cuffs and boots.
func pigment(label: String,p: Vector3) -> Color:
	if label=="skin":
		return super.pigment(label,p)
	var x := absf(p.x)
	var y := p.y
	var top := boot_top(p)
	if y<top:
		return boot_paint(p)
	if x<0.56 and y<1.70:
		var belt := belt_paint(p)
		if belt.a>0.0:
			return belt
	if label!="shirt" or (x<0.56 and y<1.55):
		if y<top+0.052:
			return Color("505631")
		var across := 0.8*(p.z-0.19)-0.6*(x-0.47)
		if x>0.38 and p.z>0.05 and Vector2(across,y-1.19).length()<0.018:
			return Color("b8965b")
		var seam := 1.0-smoothstep(0.003,0.015,absf(p.z-0.004)) if x>0.43 else 0.0
		var olive := Color("687040").lerp(Color("83854b"),smoothstep(0.42,0.51,x))
		return olive.lerp(Color("424926"),0.43*seam)
	if x>0.585 and y<1.9:
		var depth := y-1.633-0.39*(x-0.86)-0.49*(p.z-0.19)
		if depth<0.222:
			return Color("a26932") if absf(depth-0.200)<0.007 or absf(depth-0.022)<0.007 else Color("d29b54")
	if p.z>0.2 and y<2.33:
		var d := Vector3(x-0.300,y-2.198,0.7*(p.z-0.386)).length()
		for height in BUTTONS:
			d = minf(d,Vector2(x,y-height).length())
		if d<0.027:
			return BUTTON if d<0.016 else Color("744022")
		if x<0.064:
			return Color("bc8746") if x>0.055 else Color("deb06b")
		if absf(x-0.29)<0.145 and absf(y-2.158-1.6*pow(x-0.29,2.0))<0.0055:
			return Color("bb8648")
	var weave := 0.006*(sin(231*p.x+107*p.z)+sin(269*y))
	return Color("dba969").lightened(weave)

func boot_paint(p: Vector3) -> Color:
	var x := absf(p.x)
	var y := minf(p.y,0.4229)
	if y<0.086:
		return Color("392522") if y<0.066 else Color("613827")
	var dx := x-0.405
	if y>0.364:
		return Color("63331f")
	if p.z>0.135 and y>0.196 and absf(dx)<0.102:
		var row := fposmod(y-0.195,0.054)
		if absf(dx)>0.074:
			return Color("c99450") if absf(row-0.027)<0.014 else Color("67331e")
		if absf(absf(row-0.027)-absf(dx)*0.34)<0.009:
			return Color("ca945f")
		return Color("532b1d")
	return Color("995431").lerp(Color("724027"),smoothstep(0.145,0.27,y))

func boot_top(p: Vector3) -> float:
	return 0.410+0.055*p.z+0.05*(absf(p.x)-0.38)

# Transparent outside the belt.
func belt_paint(p: Vector3) -> Color:
	var x := absf(p.x)
	var y := p.y
	if p.z>0.30:
		var frame := Vector2(maxf(x-0.095,0.0),maxf(absf(y-1.568)-0.060,0.0)).length()
		if frame<0.036:
			if x>0.092 or absf(y-1.570)>0.055 or (x<0.068 and absf(y-1.570)<0.010):
				return BRASS
			return Color("67351f")
	var low := 1.507+0.018*smoothstep(0.0,0.25,p.z)
	if p.z>0.18 and absf(x-0.278)<0.040 and y>low-0.022 and y<1.652:
		return Color("855031")
	if y<low or y>1.641:
		return Color.TRANSPARENT
	return Color("a96838") if minf(y-low,1.641-y)<0.016 and minf(y-low,1.641-y)>0.006 else Color("67351f")

func finish_mask(_label: String,p: Vector3,paint: Color) -> Color:
	if p.y<0.086:
		return Color.BLUE
	if p.y<boot_top(p):
		return Color(0,0,0.5) if paint.r>0.72 else Color.RED
	if paint==BRASS or paint==BUTTON or paint==Color("b8965b"):
		return Color.GREEN
	if paint==Color("67351f") or paint==Color("a96838") or paint==Color("855031"):
		return Color.RED
	return Color.BLACK
