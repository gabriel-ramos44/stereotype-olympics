extends "res://tools/characters/whole_long.gd"
## Office shirt over dark trousers.

func _init() -> void:
	waist_cut = 1.305
	shoe_cut = 0.291
	crease = [Vector3(0,2.395,0.180),Vector3(16,2.428,0.158),Vector3(25,2.445,0.150),
		Vector3(34,2.462,0.145),Vector3(48,2.494,0.140),Vector3(56,2.512,0.155),Vector3(64,2.530,0.170)]
	rim = [Vector3(0,2.535,0),Vector3(50,2.545,0),Vector3(70,2.564,0),Vector3(90,2.570,0),
		Vector3(110,2.595,0),Vector3(130,2.612,0),Vector3(180,2.612,0)]
	collar_front = Vector3(0,2.395,0.21)
	collar_back = Vector3(0,2.61,-0.24)

func cuff_line(p: Vector3) -> float:
	return p.y-1.507-0.37*(absf(p.x)-0.80)-0.42*(p.z-0.18)

# The donor arms already follow the rig, so only the trunk is reshaped.
func settle(p: Vector3, on_arm: bool) -> Vector3:
	var limb := 1.0-smoothstep(1.70,arm_top,p.y) if on_arm else 0.0
	var shoulder := smoothstep(1.88,2.3,p.y)
	var calf := (1.0-smoothstep(0.42,1.24,p.y))*(1.0-limb)
	p.x *= 1.0+0.045*shoulder
	p.x += signf(p.x)*calf*0.019
	p.z = lerpf((p.z-0.065)*(1.0+0.09*shoulder)+0.04,p.z,limb)
	p.z -= 0.035*calf
	# Lower the top of the collar to clear the Base15 jaw and nape.
	p.y += 0.079*shoulder-0.032*smoothstep(2.40,2.56,p.y)
	p.z += 0.018*shoulder*smoothstep(0.08,0.22,p.z)
	return p
