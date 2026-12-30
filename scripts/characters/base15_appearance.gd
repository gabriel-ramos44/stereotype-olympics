extends "res://scripts/characters/character_appearance.gd"
## Optional bind-space meshes. An absent body mask keeps all 15k triangles.
@export var exposed_body: ArrayMesh
@export var shirt: ArrayMesh
@export var shorts: ArrayMesh
@export var hair: ArrayMesh
@export var footwear: ArrayMesh
@export var accessories: Array[ArrayMesh] = []
## Bare skin outside the body mesh. It shares the body material and its lighting.
@export var limbs: ArrayMesh
@export var limb_texture: Texture2D
var skin_gain := Vector3.ONE
var part_materials: Dictionary[String,Material] = {}

func parts() -> Dictionary[String,ArrayMesh]:
	var pieces: Dictionary[String,ArrayMesh] = {}
	for label in ["Shirt","Shorts","Hair","Footwear"]:
		var mesh: ArrayMesh = get(label.to_lower())
		if mesh:
			pieces[label] = mesh
	for i in accessories.size():
		if accessories[i]:
			pieces["Accessory%d" % i] = accessories[i]
	if limbs:
		pieces["Limbs"] = limbs
	return pieces

func dress(body: MeshInstance3D) -> void:
	if exposed_body:
		body.mesh = exposed_body
	var pieces := parts()
	for label in pieces:
		var piece := MeshInstance3D.new()
		piece.name = label
		piece.mesh = pieces[label]
		piece.material_override = part_materials.get(label)
		piece.skin = body.skin
		piece.skeleton = body.skeleton
		body.get_parent().add_child(piece)
