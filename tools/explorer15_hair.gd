extends "res://tools/base15_hair.gd"

func sides(s: float) -> void:
	# Sweep up from the sideburns, then behind the ear towards the nape.
	lock(Vector3(s*0.51,-0.26,0.129),Vector3(s*0.58,0.12,0.18),Vector3(s*0.53,0.08,-0.11),Vector3(s*0.41,-0.13,-0.32),0.071,0.045,0.82)
	for i in 4:
		var h := i*0.075
		lock(Vector3(s*(0.49-h*0.56),-0.05+h,0.22+h*0.8),
			Vector3(s*0.56,0.15+h,0.16+h*0.6),Vector3(s*0.52,0.04+h,-0.25),
			Vector3(s*(0.32-h*0.5),-0.30+h*0.3,-0.39),0.138+0.013*i,0.049+0.005*i,0.90+0.023*i)
	for i in 3:
		var x := s*(0.068+i*0.148)
		lock(Vector3(x-0.07,0.48,-0.26),Vector3(x+s*0.17,0.08,-0.52),Vector3(x+0.045,-0.16,-0.49),
			Vector3(x*0.83,-0.329+0.016*i,-0.39),0.177,0.055+0.003*i,0.87+0.036*i)

func crown() -> void:
	# A close comb-over. Both sides radiate from the same off-centre part.
	for i in 6:
		var z := 0.36-0.129*i
		lock(Vector3(0.203,0.49,z),Vector3(-0.04,0.54,z+0.03),
			Vector3(-0.43,0.38,z),Vector3(-0.51,0.02,z-0.22),
			0.147,0.082-0.003*i,0.96-0.014*i,18)
		lock(Vector3(0.225,0.46,z),Vector3(0.38,0.38,z),
			Vector3(0.52,0.22,z-0.04),Vector3(0.48,-0.07,z-0.23),
			0.125,0.073,0.89+0.012*i,16)
	# Stagger the tips across the forehead, just clear of the eyebrows.
	for i in 5:
		var t := i/4.0
		lock(Vector3(0.208,0.235+0.21*t,0.43-0.14*t),
			Vector3(0.12,0.145+0.28*t,0.53),
			Vector3(-0.055-0.34*t,0.004+0.205*t,0.55-0.13*t),
			Vector3(-0.282-0.23*t,-0.012+0.097*t,0.44-0.27*t),
			0.072+0.046*t,0.078+0.016*t,0.94+0.06*sin(PI*t),24)
	lock(Vector3(0.24,0.23,0.42),Vector3(0.35,0.19,0.4),
		Vector3(0.46,0.105,0.31),Vector3(0.51,-0.065,0.17),0.091,0.065,0.94,16)

