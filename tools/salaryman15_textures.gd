extends "res://tools/base15_textures.gd"

const SUIT := Color("453e40")
const LAPEL := Color("52494a")
const SHIRT := Color("fff7ef")
const BUTTON := Color("282327")

func apply(outfit: Appearance, base: Array) -> void:
	skin_color = Color("ffbd90")
	var identity := preload("res://scripts/characters/face_identity.gd").new()
	identity.brow_color = Color("302129")
	identity.eye_color = Color("281b1b")
	identity.eye_scale = Vector2(1.08,0.78)
	identity.eye_tilt_degrees = 10
	identity.brow_thickness = 1.18
	bake_skin(outfit,base,identity)
	outfit.accessories[0] = garment(outfit.accessories[0],"collar",256)
	outfit.accessories[1] = garment(outfit.accessories[1],"knot",256)
	outfit.shirt = garment(outfit.shirt,"shirt",1024)
	outfit.shorts = garment(outfit.shorts,"pants",1024)
	outfit.footwear = garment(outfit.footwear,"shoes",512,Finish.LEATHER)
	bake_limbs(outfit,512)

func pigment(label: String,p: Vector3) -> Color:
	if label=="collar":
		return SHIRT
	if label=="knot":
		var stripe := p.y+0.51*p.x
		return Color("677fa4") if absf(stripe-2.418)<0.006 else Color("253759")
	if label=="skin":
		return super.pigment(label,p)
	var y := p.y
	var x := absf(p.x)
	if y<0.293:
		if y<0.069:
			return Color("19161b")
		var dx := absf(x-0.403)
		if dx<0.096 and p.z>0.144 and y>0.159 and y<0.26 and absf(fposmod(y,0.035)-0.017)<0.007:
			return Color("62575a")
		return Color("352e32")
	if label=="shirt" and x>0.56 and y<1.72:
		# The shirt cuff lies between two sculpted creases.
		return SHIRT if y<1.547+0.366*(x-0.80)+0.365*(p.z-0.15) else SUIT
	if p.z>0.09 and x<0.39 and y>1.36:
		var v := (y-1.949)*0.505
		if x<v:
			var tie := 0.10-0.037*smoothstep(2.23,2.35,y)
			if x>tie or y>2.45:
				return SHIRT
			if y>2.39:
				return Color("233251")
			return Color("94b0d0") if fposmod(y-0.68*p.x,0.128)<0.017 else Color("293d66")
		if x<v+0.124 and y>1.91:
			return LAPEL
		if minf(Vector2(p.x-0.018,y-1.796).length(),Vector2(p.x-0.018,y-1.58).length())<0.044:
			return BUTTON
	return SUIT

func finish_mask(label: String,p: Vector3,paint: Color) -> Color:
	if p.y<0.069:
		return Color.BLUE
	if p.y<0.293:
		return Color.RED
	if paint==SUIT or paint==LAPEL:
		return Color.BLACK
	return Color(0,0,0.5)
