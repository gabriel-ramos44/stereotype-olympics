extends "res://tools/explorer15_hair.gd"

func crown() -> void:
	for side in [-1.0,1.0]:
		for i in 4:
			var z := 0.32-0.14*i
			lock(Vector3(side*0.52,0.03,z),Vector3(side*0.62,0.34,z),
				Vector3(side*0.35,0.56,-0.24),Vector3(side*0.08,0.5,-0.36),0.13,0.064,0.93,17)
	for i in 9:
		var x := (i-4)*0.106
		lock(Vector3(x,0.19,0.4),Vector3(1.38*x,0.56,0.34),
			Vector3(x,0.69,-0.15),Vector3(x*0.26,0.5,-0.36),0.107,0.075,0.95,21)
	for i in 6:
		var t := i/5.0
		var tip := Vector3(-0.47+0.74*t,0.004+0.12*pow(2*t-1,2),0.51-0.16*pow(2*t-1,2))
		lock(Vector3(0.04+0.12*t,0.53,0.20),Vector3(tip.x+0.25,0.56,0.56),
			Vector3(tip.x+0.15,0.13,0.61),tip,0.112,0.103,0.92+0.05*cos(i),22,true)
	for s in [-1.0,1.0]:
		lock(Vector3(s*0.25,0.39,0.29),Vector3(s*0.56,0.3,0.36),
			Vector3(s*0.54,-0.11,0.33),Vector3(s*0.46,-0.37,0.28),0.094,0.061,0.91,22,true)
	bun()

func bun() -> void:
	var start := count
	for j in 21:
		var t := PI*(j+0.002)/20.004
		for i in 64:
			var a := TAU*i/64.0
			var wave := 8*a+2.1*t
			var r := 1.0+0.045*cos(wave)
			var n := Vector3(sin(t)*sin(a),cos(t),sin(t)*cos(a))
			var p := Vector3(0,0.48,-0.34)+n*Vector3(0.31,0.26,0.285)*r
			var flow := Vector3(cos(t)*sin(a),-sin(t),cos(t)*cos(a))
			vertex(p,n,flow,a,t,0.93+0.08*cos(wave))
			if j>0:
				panel(start+(j-1)*64+i,start+(j-1)*64+(i+1)%64,64)
