extends "res://tools/base15_textures.gd"
## Neutral first fitting. Dedicated paint scripts can replace this later.
var colors := {}

func apply(outfit: Appearance, base: Array) -> void:
	skin_color = Color(colors.get("skin","e99a5f"))
	var face := preload("res://scripts/characters/face_identity.gd").new()
	face.brow_color = Color(colors.get("brows","694227"))
	bake_skin(outfit,base,face)
	outfit.shirt = garment(outfit.shirt,"shirt",1024)
	outfit.shorts = garment(outfit.shorts,"pants",1024)
	if outfit.footwear:
		outfit.footwear = garment(outfit.footwear,"boots",512,Finish.LEATHER)

func pigment(label: String,p: Vector3) -> Color:
	if label=="skin":
		return super.pigment(label,p)
	return Color(colors.get(label,"808890"))
