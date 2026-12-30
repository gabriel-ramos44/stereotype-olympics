extends "res://tools/salaryman15_textures.gd"

func apply(outfit: Appearance, base: Array) -> void:
	skin_color = Color("ffbd90")
	var identity := preload("res://scripts/characters/face_identity.gd").new()
	identity.brow_color = Color("302129")
	identity.eye_color = Color("281b1b")
	identity.eye_scale = Vector2(1.08,0.78)
	identity.eye_tilt_degrees = 10
	identity.brow_thickness = 1.18
	bake_skin(outfit,base,identity)
	bake_limbs(outfit,512)
	outfit.shirt = garment(outfit.shirt,"shirt",1024)
	outfit.shorts = garment(outfit.shorts,"pants",1024)
	outfit.footwear = garment(outfit.footwear,"shoes",512,Finish.LEATHER)

func pigment(label: String,p: Vector3) -> Color:
	if label=="skin" or label=="shoes":
		return super.pigment(label,p)
	var x := absf(p.x)
	var y := p.y
	if label=="pants" or (x<0.56 and y<1.59):
		if y>1.479:
			if x<0.102 and p.z>0.16 and (x>0.08 or absf(y-1.535)>0.034):
				return Color("aca8a2")
			return Color("241f21")
		return Color("393842")
	if p.z>0.15 and Vector2(x,fposmod(y-1.57,0.187)-0.0935).length()<0.021 and y<2.32:
		return Color("e5e8ed")
	if x>0.58 and y<1.72+0.29*(x-0.83):
		return Color("a4c6ed")
	return Color("a3c2ea")

func finish_mask(label: String,p: Vector3,paint: Color) -> Color:
	if label=="shoes":
		return super.finish_mask(label,p,paint)
	if paint==Color("393842"):
		return Color(0,0,0.5)
	if paint==Color("241f21"):
		return Color.RED
	if paint==Color("aca8a2"):
		return Color.GREEN
	if paint==Color("e5e8ed"):
		return Color(0,0,0.5)
	return Color.BLACK
