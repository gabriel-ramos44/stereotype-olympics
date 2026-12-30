extends "res://tools/base15_textures.gd"
const Whole = preload("res://tools/characters/whole_white_jacket.gd")
const Shell = preload("res://tools/base15_shell.gd")
const GREEN := Color("07895f")
const WHITE := Color("eadfd1")

func apply(outfit: Appearance, base: Array) -> void:
	skin_color = Color("ad603b")
	shadow_color = Color("703321")
	flush_color = Color("a4422c")
	var identity := preload("res://scripts/characters/face_identity.gd").new()
	identity.brow_color = Color("2e1911")
	identity.eye_color = Color("211310")
	bake_skin(outfit,base,identity)
	bake_limbs(outfit,512)
	outfit.accessories[0] = garment(outfit.accessories[0],"collar",512)
	outfit.shirt = garment(outfit.shirt,"shirt",1024)
	outfit.shorts = garment(outfit.shorts,"pants",1024)
	outfit.footwear = garment(outfit.footwear,"shoes",512,Finish.LEATHER)

func pigment(label: String,p: Vector3) -> Color:
	if label=="skin":
		var skin := super.pigment(label,p)
		if p.z>0.25 and absf(p.y-2.91)<0.06:
			var u := absf(p.x)/0.154
			var center := 2.906+0.014*sin(PI*u)-0.017*u
			var radius := 0.032*pow(maxf(0.0,1.0-pow((u-0.44)/0.56,2)),0.8)
			if u<1.0:
				return skin.lerp(Color("301914"),1.0-smoothstep(radius-0.004,radius+0.004,absf(p.y-center)))
		return skin
	if label=="collar":
		return GREEN.darkened(0.2) if p.y<1.8 else GREEN
	var x := absf(p.x)
	var y := p.y
	if label=="shoes":
		if y<0.077: return Color("d7cdc3")
		if absf(y-0.15+p.z*0.25)<0.028 and x>0.475: return GREEN
		return Color("fffaf3").lerp(Color("958272"),smoothstep(0.200,0.243,y-0.056*smoothstep(0.0,0.12,p.z))*0.65)
	# The trunk below the chest only moved back when it was fitted.
	var source := p+Vector3(0,0,0.025)
	var edge := Whole.waist_line(source)
	if label=="pants":
		return Color("e3d9cd").darkened(0.08*smoothstep(-0.10,0.0,edge))
	if x>0.55 and y<1.85:
		var cuff := Whole.cuff_height(p)
		if cuff<0.124:
			return GREEN.darkened(0.28*smoothstep(0.095,0.124,cuff))
		return WHITE.darkened(0.18*(1.0-smoothstep(0.124,0.148,cuff)))
	var vent := 1.0
	if p.z>0.20 and y<1.51:
		vent = maxf(0.0,x-Shell.sample(Whole.VENT,y).y)
	# Centres of the three embossed buttons in the fitted mesh.
	if p.z>0.30 and x<0.09:
		for h in [1.63,1.87,2.142]:
			var r := Vector2(p.x-0.015,y-h).length()
			if r<0.052: return Color("f8db9d").darkened(0.22*smoothstep(0.032,0.052,r))
			if r<0.063: return Color("b99e7d")
	var seam := minf(edge,vent*0.8)
	if p.z>0.21 and y>1.5:
		seam = minf(seam,x+0.022)
	var stitch := 1.0-smoothstep(0.0,0.009,absf(seam-0.026))
	return WHITE.darkened(0.14*stitch+0.12*(1.0-smoothstep(0.0,0.018,seam)))
