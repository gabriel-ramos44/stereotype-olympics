extends "res://tools/base15_textures.gd"
const Kurta = preload("res://tools/characters/whole_kurta.gd")
const Shell = preload("res://tools/base15_shell.gd")
const BUTTONS := [1.470,1.622,1.778,1.955]
# Fold under the standing collar, as [angle from the front, height, unused].
const COLLAR: Array[Vector3] = [Vector3(0,2.455,0),Vector3(72,2.455,0),Vector3(90,2.500,0),Vector3(110,2.520,0),
	Vector3(130,2.518,0),Vector3(150,2.502,0),Vector3(180,2.484,0)]
const GOLD := Color("ffc438")
const BRAID := Color("e99419")
const IVORY := Color("eed4b4")
const ORANGE := Color("f56411")

func apply(outfit: Appearance, base: Array) -> void:
	skin_color = Color("c4764b")
	shadow_color = Color("823a24")
	flush_color = Color("b04c31")
	var identity := preload("res://scripts/characters/face_identity.gd").new()
	identity.brow_color = Color("2d1813")
	identity.eye_color = Color("221313")
	identity.brow_thickness = 1.25
	bake_skin(outfit,base,identity)
	outfit.accessories[0] = garment(outfit.accessories[0],"leaves",512,Finish.METAL)
	outfit.shirt = garment(outfit.shirt,"shirt",1024)
	outfit.shorts = garment(outfit.shorts,"pants",1024)
	outfit.footwear = garment(outfit.footwear,"shoes",512,Finish.LEATHER)
	bake_limbs(outfit,512)

func embroidery(depth: float,along: float) -> Color:
	if absf(depth-0.051)>0.036:
		return GOLD
	var leaf := fposmod(along-absf(depth-0.051)*0.85,0.073)
	return GOLD if leaf<0.038 else BRAID

func pigment(label: String,p: Vector3) -> Color:
	var x := absf(p.x)
	var y := p.y
	match label:
		"leaves":
			return Color("ffcf54")
		"shoes":
			if y<0.076:
				return Color("e5d6c8")
			if p.z>0.165 and absf(x-0.40)<0.105 and y>0.147 and fposmod(y,0.034)<0.009:
				return Color("d8c7ba")
			return Color("fff9f0")
		"pants":
			return Color("00847a") if y>0.39 else Color("08776e")
		"shirt":
			return cloth(p,x,y)
	return super.pigment(label,p)

func cloth(p: Vector3,x: float,y: float) -> Color:
	if x>0.57 and y<1.94:
		var d := Kurta.above_cuff(p)
		# Ten leaves around the wrist.
		return embroidery(d+0.004,atan2(x-0.83,p.z-0.15)*0.73/TAU) if d<0.094 else ORANGE
	# Follow the rolled hem up over the hips and around the front vent.
	var hem := y-1.265-0.022*smoothstep(-0.18,0.22,-p.z)-0.031*smoothstep(0.32,0.5,x)
	if p.z>0.22:
		hem -= maxf(0.0,0.114-2.15*x)
	if hem<0.094:
		return embroidery(hem,atan2(p.x,p.z)*0.43)
	if x<0.36 and y>Shell.sample(COLLAR,rad_to_deg(atan2(x,p.z-0.03))).y:
		return Color("d1ad83") if p.z>0.18 and x<0.007 else IVORY
	if p.z<0.10 or x>0.36:
		return ORANGE
	for button in BUTTONS:
		if Vector2(x,y-button).length()<0.062:
			return GOLD
	var trim := Shell.sample(Kurta.TRIM,y)
	# Stop on top of the relief, before its steep side stretches the edge.
	trim.z -= 0.012
	if x<trim.y:
		return Color("deb992") if x<0.007 else IVORY
	if x<trim.z:
		return GOLD if minf(x-trim.y,trim.z-x)<0.019 else BRAID
	return Color("c54810") if x<0.007 else ORANGE

func finish_mask(label: String,p: Vector3,paint: Color) -> Color:
	match label:
		"leaves":
			return Color(0,0.74,0.16)
		"shoes":
			return Color.BLUE if p.y<0.076 else Color.RED
	if paint==GOLD or paint==BRAID:
		return Color(0,0.85,0.1)
	if paint==IVORY:
		return Color(0,0,0.5)
	return Color.BLACK
