extends "res://tools/base15_hair.gd"

func sides(s: float) -> void:
	# Sweep up from the sideburns, then behind the ear towards the nape.
	lock(Vector3(s*0.51,-0.26,0.129),Vector3(s*0.58,0.12,0.18),Vector3(s*0.53,0.08,-0.11),Vector3(s*0.41,-0.13,-0.32),0.067,0.059,0.86)
	for i in 4:
		var h := i*0.075
		lock(Vector3(s*(0.49-h*0.56),-0.05+h,0.22+h*0.8),
			Vector3(s*0.56,0.15+h,0.16+h*0.6),Vector3(s*0.52,0.04+h,-0.25),
			Vector3(s*(0.32-h*0.5),-0.30+h*0.3,-0.39),0.138+0.013*i,0.076+0.010*i,0.90+0.023*i)
	for i in 3:
		var x := s*(0.068+i*0.148)
		lock(Vector3(x-0.07,0.48,-0.26),Vector3(x+s*0.17,0.08,-0.52),Vector3(x+0.045,-0.16,-0.49),
			Vector3(x*0.83,-0.385+0.018*i,-0.39),0.166,0.088+0.005*i,0.91)

func crown() -> void:
	# Parallel arcs over the skull, with the roots hidden behind the quiff.
	for i in 6:
		var x := (i-2.5)*0.138
		var bend := 0.088*sin(i*1.42)
		lock(Vector3(x,0.335+0.045*sin(i),0.39),Vector3(x+bend,0.59,0.42),
			Vector3(x-bend,0.56,-0.34),Vector3(x*0.87,-0.23,-0.48),
			0.165+0.024*cos(i*2.0),0.153-0.046*absf(x)/0.345+0.021*sin(i*2.3),0.99,20)
	for side: float in [-1.0,1.0]:
		lock(Vector3(0.28*side,0.16,0.43),Vector3(0.41*side,0.46,0.34),
			Vector3(0.54*side,0.31,0.03),Vector3(0.44*side,-0.03,-0.31),0.115,0.136,0.97,16)
	# Short upright rolls fan from a shallow point on the forehead.
	for i in 4:
		var x := (i-1.5)*0.175
		var root := -0.10+0.53*x
		var y := 0.076+absf(x)*0.43
		var h := 0.55+0.052*sin(i*2.0)
		lock(Vector3(root,y,0.52),Vector3(root+0.68*x-0.045,0.33,0.64),
			Vector3(x*1.35+0.065,h,0.45),Vector3(x,0.48,0.21),
			0.168+0.028*sin(i*2.0),0.18-absf(x)*0.16+0.021*sin(i*2.8),1.0,17,true)
