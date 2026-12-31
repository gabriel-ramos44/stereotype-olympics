extends "res://tools/black_turban15_textures.gd"
const SHAWL := Color("5b352b")

func _init() -> void:
	tunic = Color("d3b78f")
	vest = Color("472a25")
	trousers = Color("ab9170")
	turban = Color("d2bd9e")
	leather = Color("5a3628")
	sole = Color("442820")
	hair_dark = Color("56565c")
	hair_light = Color("a3a3a9")
	moustache_shade = 0.38

func apply(outfit: Appearance, base: Array) -> void:
	super.apply(outfit,base)
	outfit.accessories[1] = garment(outfit.accessories[1],"shawl",512)

func features(identity: Appearance.Identity) -> void:
	super.features(identity)
	identity.brow_color = Color("3d3b3f")
	identity.brow_thickness = 1.75

func pigment(label: String, p: Vector3) -> Color:
	return SHAWL if label=="shawl" else super.pigment(label,p)
