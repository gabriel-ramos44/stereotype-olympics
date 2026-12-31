extends "res://tools/base15_textures.gd"
const CLOTH := Color("e3b47c")
const VEST := Color("73402b")
## The sleeves share the shirt atlas. Lift them while baking, so that they get
## their own islands and neither colour bleeds over the armhole.
const LIFT := Vector3(0,10,0)
const Shell = preload("res://tools/base15_shell.gd")
const SOLE := Color("46281c")
## Sculpted strap edges, as [angle over the foot from its outer side, z, unused].
const INSTEP: Array[Vector3] = [Vector3(0,0.140,0),Vector3(40,0.180,0),Vector3(60,0.210,0),Vector3(80,0.232,0),
	Vector3(100,0.250,0),Vector3(127,0.258,0),Vector3(140,0.247,0),Vector3(160,0.220,0),Vector3(180,0.188,0)]
const TOE_BACK: Array[Vector3] = [Vector3(0,0.165,0),Vector3(40,0.207,0),Vector3(60,0.240,0),Vector3(100,0.285,0),
	Vector3(127,0.300,0),Vector3(160,0.300,0),Vector3(180,0.285,0)]
const TOE_FRONT: Array[Vector3] = [Vector3(0,0.240,0),Vector3(15,0.285,0),Vector3(33,0.335,0),Vector3(70,0.358,0),
	Vector3(100,0.370,0),Vector3(127,0.385,0),Vector3(147,0.396,0),Vector3(180,0.385,0)]

func apply(outfit: Appearance,base: Array) -> void:
	skin_color = Color("db8d59")
	flush_color = Color("bf5b37")
	shadow_color = Color("a24e2d")
	var identity := preload("res://scripts/characters/face_identity.gd").new()
	identity.brow_color = Color("412017")
	identity.eye_color = Color("221311")
	bake_skin(outfit,base,identity)
	outfit.shirt = garment(outfit.shirt,"shirt",1024)
	outfit.shorts = garment(outfit.shorts,"pants",1024)
	outfit.footwear = garment(outfit.footwear,"shoes",512)
	outfit.hair = garment(outfit.hair,"beard",512)
	outfit.accessories[0] = garment(outfit.accessories[0],"wrap",1024)
	bake_limbs(outfit,512)

func garment(old: ArrayMesh,label: String,size: int,finish := Finish.CLOTH) -> ArrayMesh:
	if label!="shirt":
		return super.garment(old,label,1024 if label=="shoes" else size,finish)
	var painted := super.garment(shifted(old,LIFT),label,size,finish)
	var mesh := shifted(painted,-LIFT)
	mesh.surface_set_material(0,painted.surface_get_material(0))
	return mesh

# The red channel marks the sleeves.
static func shifted(mesh: ArrayMesh,offset: Vector3) -> ArrayMesh:
	var data := mesh.surface_get_arrays(0)
	for i in data[Mesh.ARRAY_VERTEX].size():
		if data[Mesh.ARRAY_COLOR][i].r>0.5:
			data[Mesh.ARRAY_VERTEX][i] += offset
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return result

func occlusion(p: Vector3,normal: Vector3) -> float:
	return super.occlusion(p-LIFT if p.y>8.0 else p,normal)

func pigment(label: String,p: Vector3) -> Color:
	if label=="skin": return super.pigment(label,p)
	if label=="wrap": return Color("393240")
	if label=="beard": return Color("532818")
	if p.y>8.0:
		p -= LIFT
		var hem := p.y-1.703-0.50*(absf(p.x)-0.80)-0.65*(p.z-0.13)
		return CLOTH.darkened(0.16*(1.0-smoothstep(0.0,0.012,absf(hem))))
	var x := absf(p.x)
	var y := p.y
	if y<0.105: return SOLE
	if y<0.34:
		var depth := strap(p)
		return VEST.darkened(0.25*(1.0-smoothstep(0.004,0.012,depth))) if depth>0.0 else skin_color
	if y<0.447: return Color("d29b62")
	if y<1.40-0.015*smoothstep(-0.15,0.25,p.z):
		return CLOTH.darkened(0.19*(1.0-smoothstep(0,0.014,absf(y-1.035))) if y>1.0 else 0.0)
	# Follow the sculpted step of the vest, its round corners and the open collar.
	var border := 0.134-0.045*smoothstep(1.45,2.2,y)
	if p.z>0:
		border = 0.126-0.048*smoothstep(1.44,1.86,y)-0.02*smoothstep(1.86,2.20,y)+0.07*smoothstep(2.30,2.50,y)
		border += 0.015*(1.0-smoothstep(1.405,1.47,y))
	if p.z>0.1 and x<border:
		return CLOTH
	if p.z>0.05 and absf(y-1.735)<0.042 and absf(x-0.325)<0.108: return Color("582e1c")
	return VEST.darkened(0.23*(1.0-smoothstep(0,0.012,minf(absf(x-border-0.025),absf(y-1.425)))))

# Distance inside the leather. Negative on the ankle, between the straps and on the toes.
func strap(p: Vector3) -> float:
	var out := absf(p.x)-0.385-0.19*p.z
	var angle := clampf(rad_to_deg(atan2(p.y-0.11,out)),0.0,180.0)
	var instep := Shell.sample(INSTEP,angle).y
	if p.z>instep:
		return minf(p.z-Shell.sample(TOE_BACK,angle).y,Shell.sample(TOE_FRONT,angle).y-p.z)
	# The leather dips in a V under each side of the ankle.
	var side := smoothstep(-0.08,0.08,out)
	var ahead := p.z-lerpf(0.04,-0.02,side)
	var slope := lerpf(1.13,0.69,side) if ahead>0.0 else lerpf(0.45,0.59,side)
	return minf(instep-p.z,0.8*(lerpf(0.190,0.205,side)+slope*absf(ahead)-p.y))

func finish_mask(label: String,p: Vector3,paint: Color) -> Color:
	if label!="shoes":
		return super.finish_mask(label,p,paint)
	if paint==SOLE:
		return Color.BLUE
	# The end of the trousers takes their dye.
	if p.y>=0.34:
		return Color.BLACK
	return Color(0,0,0.5) if paint==skin_color else Color.RED
