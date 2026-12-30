extends "res://tools/characters/suit.gd"

func add_neckwear(outfit: Outfit) -> void:
	outfit.accessories.append(neckwear(false))

func cuff_inner(p: Vector3) -> Vector3:
	return p.lerp(Vector3(signf(p.x)*0.82,1.67,0.13),0.53)
