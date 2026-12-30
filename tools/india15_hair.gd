extends "res://tools/explorer15_hair.gd"

func front_line(_phi: float, angle: float) -> float:
	return 0.14+0.13*smoothstep(0.0,0.47,angle)-0.09*smoothstep(0.54,0.99,angle)

func crown() -> void:
	for s in [-1.0,1.0]:
		for i in 3:
			var h := 0.083*i
			lock(Vector3(s*0.46,0.16+h,0.26),Vector3(s*0.60,0.28+h,0.01),
				Vector3(s*0.51,0.12+h,-0.32),Vector3(s*0.29,-0.17+h,-0.44),0.12,0.069,0.94,18)
		for i in 4:
			var z := 0.36-0.133*i
			lock(Vector3(s*0.51,0.015,z),Vector3(s*0.64,0.32,z+0.05),
				Vector3(s*0.36,0.56,-0.27),Vector3(s*0.31,0.04,-0.47),0.125,0.08,0.94,19)
	# Lift from a tapered point at the forehead, then sweep over the crown.
	for i in 7:
		var x := (i-3)*0.141
		var h := 1.0-absf(x)*1.48
		lock(Vector3(x*0.81,0.098+absf(x)*0.46,0.51),
			Vector3(x*1.18+0.17,0.41,0.76),Vector3(x-0.29,0.87,-0.18),
			Vector3(x*0.83,0.01,-0.52),0.128+0.029*h,0.065+0.054*h,0.94+0.085*cos(i*2.1),27,false)
	# Broad, asymmetric S-curves rise from the widow's peak then turn back.
	for guide in [
		[Vector3(-0.31,0.24,0.43),Vector3(-0.53,0.49,0.5),Vector3(-0.12,0.62,0.23),Vector3(-0.39,0.45,-0.23),0.129,0.142,0.89],
		[Vector3(0.29,0.23,0.41),Vector3(0.53,0.41,0.48),Vector3(0.13,0.61,0.20),Vector3(0.38,0.38,-0.30),0.137,0.149,0.98],
		[Vector3(-0.16,0.16,0.49),Vector3(-0.48,0.43,0.59),Vector3(0.04,0.54,0.27),Vector3(-0.26,0.52,-0.33),0.137,0.206,1.07],
		[Vector3(0.10,0.15,0.52),Vector3(0.48,0.37,0.57),Vector3(-0.11,0.56,0.24),Vector3(0.28,0.55,-0.36),0.146,0.193,0.97],
		[Vector3(0,0.075,0.53),Vector3(0.15,0.35,0.74),Vector3(-0.39,0.42,0.37),Vector3(0.14,0.57,-0.22),0.158,0.239,1.14]]:
		lock(guide[0],guide[1],guide[2],guide[3],guide[4],guide[5],guide[6],30,true)