extends RefCounted
const UVMap = preload("res://tools/base15_uv.gd")
const Mouths = preload("res://assets/characters/faces/shared/mouths.svg")
const Appearance = preload("res://scripts/characters/base15_appearance.gd")
enum Finish { CLOTH, LEATHER, METAL }
var skin_color := Color("e99a5f")
var flush_color := Color("e56447")
var shadow_color := Color("b05236")
var current_finish := Finish.CLOTH
var finish_image: Image
var textiles := {}
var surface := TriangleMesh.new()

# Local cosine-weighted occlusion as in character_ao.py, baked into the atlas.
func occlusion(p: Vector3, normal: Vector3) -> float:
	var frame := Basis.looking_at(-normal,Vector3.RIGHT if absf(normal.y)>0.9 else Vector3.UP)
	var start := p+normal*0.005
	var blocked := 0.0
	for i in 32:
		var r := (i+0.5)/32.0
		var a := i*2.39996323
		var ray := frame*Vector3(sqrt(r)*cos(a),sqrt(r)*sin(a),sqrt(1.0-r))
		var hit := surface.intersect_segment(start,start+ray*0.14)
		if not hit.is_empty():
			blocked += 1.0-start.distance_squared_to(hit.position)/(0.14*0.14)
	return minf(0.48,blocked/32.0)


static func material(finish: Finish, texture: Texture2D = null, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture
	m.albedo_color = tint
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	match finish:
		Finish.CLOTH:
			m.roughness = 0.83
			m.metallic_specular = 0.32
		Finish.LEATHER:
			m.roughness = 0.49
		Finish.METAL:
			m.roughness = 0.32
			m.metallic = 0.9
	return m

func bake_skin(outfit: Appearance, base: Array, identity: Appearance.Identity) -> void:
	var faces := PackedVector3Array()
	for index in base[Mesh.ARRAY_INDEX]:
		faces.append(base[Mesh.ARRAY_VERTEX][index])
	for mesh: ArrayMesh in outfit.parts().values():
		faces.append_array(mesh.get_faces())
	surface.create_from_faces(faces)
	outfit.face_region = Rect2(0,-0.105,1,0.95)
	outfit.mouth_atlas = Mouths

	outfit.happy_frame = 4
	outfit.angry_frame = 5
	outfit.surprised_frame = 6
	outfit.worried_frame = 7
	preload("res://tools/base15_faces.gd").configure(outfit,identity)
	outfit.skin_texture = paint(base,"skin",1024)
	outfit.clean_face_texture = outfit.skin_texture

func garment(old: ArrayMesh, label: String, size: int, finish := Finish.CLOTH) -> ArrayMesh:
	var data := UVMap.unwrap(old.surface_get_arrays(0),0.0055)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/characters/base15_variant.gdshader")
	current_finish = finish
	finish_image = Image.create(size,size,false,Image.FORMAT_RGBA8)
	mat.set_shader_parameter("cloth_map",paint(data,label,size))
	finish_image.fix_alpha_edges()
	finish_image.convert(Image.FORMAT_RGB8)
	finish_image.generate_mipmaps()
	mat.set_shader_parameter("finish_map",ImageTexture.create_from_image(finish_image))
	mat.set_shader_parameter("textile",int(textiles.get(label,0)))
	finish_image = null
	mesh.surface_set_material(0,mat)
	return mesh

# Donor hands or limbs that continue the skin outside the Base15 atlas. They
# share the body material at runtime. A black red channel selects their texture.
func bake_limbs(outfit: Appearance, size: int) -> void:
	var data := UVMap.unwrap(outfit.limbs.surface_get_arrays(0),0.0055,true)
	var mask: PackedColorArray = data[Mesh.ARRAY_COLOR]
	mask.fill(Color(0,1,1,0))
	data[Mesh.ARRAY_COLOR] = mask
	outfit.limb_texture = paint(data,"skin",size)
	outfit.limbs = ArrayMesh.new()
	outfit.limbs.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)

# Inverse rasterization, once during asset generation. No texture updates in play.
func paint(data: Array, label: String, size: int) -> Texture2D:
	var pts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var img := Image.create(size,size,false,Image.FORMAT_RGBA8)
	var shade := PackedFloat32Array()
	shade.resize(pts.size())
	for j in pts.size():
		shade[j] = occlusion(pts[j],normals[j].normalized())
	for i in range(0,idx.size(),3):
		var a := idx[i]
		var b := idx[i+1]
		var c := idx[i+2]
		var origin := uv[a]*size
		var end := uv[b]*size
		var tip := uv[c]*size
		var low := Vector2i(origin.min(end).min(tip).floor()).max(Vector2i.ZERO)
		var high := Vector2i(origin.max(end).max(tip).ceil()).min(Vector2i.ONE*size)
		var frame := Transform2D(end-origin,tip-origin,origin)
		if absf(frame.determinant()) < 0.000001:
			continue
		var inv := frame.affine_inverse()
		for y in range(low.y,high.y):
			for x in range(low.x,high.x):
				var w := inv*Vector2(x+0.5,y+0.5)
				var t := 1.0-w.x-w.y
				if minf(t,minf(w.x,w.y)) < -0.001:
					continue
				var p := pts[a]*t+pts[b]*w.x+pts[c]*w.y
				var color := pigment(label,p)
				if finish_image:
					finish_image.set_pixel(x,y,finish_mask(label,p,color))
				var ao := shade[a]*t+shade[b]*w.x+shade[c]*w.y
				color *= Color.WHITE.lerp(Color(0.60,0.28,0.18) if label=="skin" else Color(0.26,0.35,0.43),ao)
				color.a = 1.0
				img.set_pixel(x,y,color)
	img.fix_alpha_edges()
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func pigment(label: String,p: Vector3) -> Color:
	assert(label == "skin", "Override pigment for each painted garment")
	var x := absf(p.x)
	var y := p.y
	var z := p.z
	var blush := exp(-pow((x-0.34)/0.135,2.0)-pow((y-3.015)/0.082,2.0))*smoothstep(0.26,0.45,z)
	var ear := smoothstep(0.55,0.63,x)*smoothstep(2.77,2.99,y)
	var shadow := smoothstep(2.97,3.42,y)+exp(-pow((y-2.555)/0.085,2.0))
	var knee := exp(-pow((y-0.90)/0.16,2.0))*smoothstep(0.08,0.25,z)
	var tan := skin_color.lerp(flush_color,0.36*blush+0.26*ear+0.14*knee)
	return tan.lerp(shadow_color,0.28*shadow)

func finish_mask(_label: String,_p: Vector3,_paint: Color) -> Color:
	match current_finish:
		Finish.LEATHER: return Color.RED
		Finish.METAL: return Color.GREEN
	return Color.BLACK
