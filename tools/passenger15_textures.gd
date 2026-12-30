extends "res://tools/base15_textures.gd"
const Shell = preload("res://tools/base15_shell.gd")
## Lower edge of the raised collar leaves, as [angle from the front, height, unused].
const LEAF: Array[Vector3] = [Vector3(0,2.431,0),Vector3(3.2,2.420,0),Vector3(7,2.401,0),Vector3(10.2,2.382,0),
	Vector3(14.5,2.359,0),Vector3(18.2,2.349,0),Vector3(22,2.337,0),Vector3(29,2.334,0),Vector3(38,2.334,0),
	Vector3(42,2.343,0),Vector3(48,2.355,0),Vector3(54.7,2.369,0),Vector3(58,2.382,0),Vector3(61.6,2.397,0),
	Vector3(65.5,2.416,0),Vector3(69.3,2.430,0),Vector3(73,2.445,0),Vector3(78,2.457,0),Vector3(89,2.471,0)]

func apply(outfit: Appearance, base: Array) -> void:
	skin_color = Color("ffbe98")
	var identity := preload("res://scripts/characters/face_identity.gd").new()
	identity.eye_color = Color("311c22")
	identity.brow_color = Color("44232b")
	identity.eye_scale = Vector2(1.05,0.88)
	identity.eye_tilt_degrees = 8
	identity.brow_thickness = 0.88
	identity.neutral_brow = PackedInt32Array([17,10,13])
	bake_skin(outfit,base,identity)
	outfit.shirt = garment(outfit.shirt,"shirt",1024)
	outfit.shorts = garment(outfit.shorts,"pants",1024)
	outfit.footwear = garment(outfit.footwear,"shoes",512,Finish.LEATHER)
	bake_limbs(outfit,512)

func pigment(label: String,p: Vector3) -> Color:
	if label=="pants":
		return Color("373341")
	if label=="shoes":
		return Color("19141b") if p.y<0.075 else Color("31242b")
	if label!="shirt":
		return super.pigment(label,p)
	var x := absf(p.x)
	if p.z>0.145 and x<0.06 and p.y<2.36:
		if Vector2(x,fposmod(p.y-1.45,0.154)-0.077).length()<0.023:
			return Color("fff0de")
		if absf(x-0.04)<0.005:
			return Color("ad79ae")
	if x>0.59 and p.y<1.663+0.33*(x-0.765)+0.35*(p.z-0.13):
		return Color("c394d1")
	return collar_edge(p)

# A stitched border on the leaves and a soft shadow on the blouse below them.
func collar_edge(p: Vector3) -> Color:
	var cloth := Color("cca9d7")
	var angle := rad_to_deg(atan2(absf(p.x),p.z))
	if p.y<2.25 or angle>89.0:
		return cloth
	var above := p.y-Shell.sample(LEAF,angle).y
	var amount := 1.0-smoothstep(66.0,88.0,angle)
	if above>=0.0:
		return cloth.lerp(Color("b184bd"),0.75*amount*(1.0-smoothstep(0.008,0.014,above)))
	return cloth.lerp(Color("9270a6"),0.60*amount*(1.0-smoothstep(0.0,0.045,-above)))

func finish_mask(label: String,p: Vector3,paint: Color) -> Color:
	if label=="shoes":
		return Color.BLUE if p.y<0.075 else Color.RED
	return Color(0,0,0.5) if paint==Color("fff0de") else Color.BLACK
