extends "res://tools/turban15_textures.gd"
## Closed shoes, bare ankles and streaked hair for the turbans taken from the donor.
const Shape = preload("res://tools/characters/whole_turban.gd")
var shape: Shape = Shape.new()
var tunic := Color("cdc4c4")
var vest := Color("2f2e36")
var trousers := Color("5a5859")
var turban := Color("2d2b32")
var leather := Color("4b2c23")
var sole := Color("3a221c")
var hair_dark := Color("1d1919")
var hair_light := Color("352d2b")
var moustache_shade := 0.0

func apply(outfit: Appearance, base: Array) -> void:
	skin_color = Color("d98650")
	flush_color = Color("bd5532")
	shadow_color = Color("a04b2b")
	var identity := preload("res://scripts/characters/face_identity.gd").new()
	features(identity)
	bake_skin(outfit,base,identity)
	outfit.shirt = garment(outfit.shirt,"shirt",1024)
	outfit.shorts = garment(outfit.shorts,"pants",1024)
	outfit.footwear = garment(outfit.footwear,"shoes",512)
	outfit.hair = garment(outfit.hair,"beard",1024)
	outfit.hair.surface_get_material(0).set_shader_parameter("weave_strength",0.0)
	outfit.accessories[0] = garment(outfit.accessories[0],"wrap",1024)
	bake_limbs(outfit,512)

# Empty texels are black. Distant mipmaps would draw them as dark seams.
func paint(data: Array, label: String, size: int) -> Texture2D:
	var image := super.paint(data,label,size).get_image()
	image.clear_mipmaps()
	var small := image.duplicate() as Image
	small.resize(64,64,Image.INTERPOLATE_NEAREST)
	var mean := Vector3.ZERO
	var count := 0
	for y in 64:
		for x in 64:
			var c := small.get_pixel(x,y)
			if c!=Color.BLACK:
				mean += Vector3(c.r,c.g,c.b)
				count += 1
	mean /= maxi(count,1)
	for y in size:
		for x in size:
			if image.get_pixel(x,y)==Color.BLACK:
				image.set_pixel(x,y,Color(mean.x,mean.y,mean.z))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func features(identity: Appearance.Identity) -> void:
	identity.brow_color = Color("1c1514")
	identity.eye_color = Color("1f1311")
	identity.brow_thickness = 1.5
	identity.neutral_brow = PackedInt32Array([11,15,20])

func pigment(label: String, p: Vector3) -> Color:
	match label:
		"skin": return super.pigment(label,p)
		"wrap": return turban
		"beard": return strands(p)
		"shoes": return shoe(p)
		"pants":
			# Stitching over the gathered ankle band.
			return trousers.darkened(0.16*(1.0-smoothstep(0.0,0.010,absf(p.y-0.345))))
	if p.y>8.0:
		return sleeve(p-LIFT)
	return trunk(p)

func sleeve(p: Vector3) -> Color:
	var hem := shape.cuff_line(p)-0.115
	return tunic.darkened(0.13*(1.0-smoothstep(0.0,0.011,absf(hem))))

# Half width of the open front, read from the sculpted step of the vest.
const PLACKET: Array[Vector3] = [Vector3(1.24,0.185,0),Vector3(1.27,0.150,0),Vector3(1.30,0.137,0),Vector3(1.40,0.122,0),
	Vector3(1.60,0.102,0),Vector3(1.80,0.090,0),Vector3(1.95,0.080,0),Vector3(2.10,0.076,0),
	Vector3(2.33,0.076,0),Vector3(2.38,0.080,0)]
## Foot of the standing collar, as [angle from the front, height, unused].
const COLLAR: Array[Vector3] = [Vector3(0,2.36,0),Vector3(15,2.375,0),Vector3(30,2.402,0),Vector3(45,2.437,0),
	Vector3(60,2.464,0),Vector3(90,2.482,0),Vector3(120,2.480,0),Vector3(180,2.470,0)]

func trunk(p: Vector3) -> Color:
	var x := absf(p.x)
	# Heights keep the lift of the shoulders and hem added by the fit.
	var y := p.y-0.09*smoothstep(1.88,2.39,p.y)
	var angle := rad_to_deg(atan2(x,p.z+0.02))
	# The skin shows in the notch of the collar.
	var notch := 0.55*(p.y-2.405)-x if p.z>0.12 else -1.0
	if notch>0.004:
		return skin_color
	var collar := smoothstep(-0.003,0.003,collar_height(p,angle))
	var hem := vest_hem(p)
	if y<hem:
		return tunic.darkened(0.12*(1.0-smoothstep(0.0,0.02,hem-y)))
	var edge := x-Shell.sample(PLACKET,y).y
	# Leave the wall of the step on the vest, so the line falls on flat cloth.
	var open := 1.0-smoothstep(-0.015,-0.009,edge) if p.z>0.08 else 0.0
	var seam := minf(absf(y-hem-0.028),absf(edge-0.022) if p.z>0.08 else 1.0)
	return vest.darkened(0.25*(1.0-smoothstep(0.0,0.009,seam))).lerp(tunic,maxf(open,collar)).lerp(skin_color,smoothstep(-0.004,0.004,notch))

func collar_height(p: Vector3, angle: float) -> float:
	return p.y-Shell.sample(COLLAR,angle).y if Vector2(p.x,p.z).length()<0.36 else -1.0

func vest_hem(p: Vector3) -> float:
	var front := 1.240+0.028*smoothstep(0.28,0.47,absf(p.x))
	return lerpf(1.295,front,smoothstep(0.05,0.30,p.z))

func shoe(p: Vector3) -> Color:
	if p.y<0.052:
		return sole
	var rim := throat(p)
	if rim<0.0:
		return skin_color
	return leather.darkened(0.28*(1.0-smoothstep(0.004,0.014,rim)))

# Distance under the opening. It dips beside the ankle and closes over the instep.
func throat(p: Vector3) -> float:
	const RIM: Array[Vector3] = [Vector3(-0.26,0.222,0),Vector3(-0.16,0.200,0),Vector3(-0.05,0.168,0),
		Vector3(0.05,0.170,0),Vector3(0.14,0.215,0),Vector3(0.21,0.262,0),Vector3(0.24,0.40,0)]
	return Shell.sample(RIM,p.z).y-p.y

# Fine streaks that fall with the beard and fan out around the head.
func strands(p: Vector3) -> Color:
	var angle := atan2(p.x,p.z+0.02)
	var flow := angle*34.0+2.2*sin(p.y*9.0+angle*3.0)
	var tone := 0.5+0.28*sin(flow)+0.22*sin(flow*2.7+1.3+p.y*4.0)
	var color := hair_dark.lerp(hair_light,clampf(tone,0.0,1.0))
	# The moustache stands in front of the upper lip.
	return color.darkened(moustache_shade*smoothstep(2.70,2.77,p.y)*(1.0-smoothstep(0.24,0.33,absf(p.x)))) if p.z>0.30 else color

func finish_mask(label: String, _p: Vector3, paint: Color) -> Color:
	if label=="shoes":
		return Color.BLUE if paint==sole else (Color(0,0,0.5) if paint==skin_color else Color.RED)
	# Hair keeps its own colour in every palette.
	return Color(0,0,0.5) if label=="beard" or paint==skin_color else Color.BLACK
