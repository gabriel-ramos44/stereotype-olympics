extends "res://tools/explorer15_hair.gd"

func crown() -> void:
	# Broad swept crown and separate pointed locks over the forehead.
	for i in 7:
		var x := (i-3)*0.131
		lock(Vector3(0.16,0.32,0.32),Vector3(x-0.155,0.66,0.39),
			Vector3(x*1.27,0.49,-0.34),Vector3(x,0.035,-0.48),0.138,0.133+0.012*cos(i),0.95,20)
	for i in 4:
		var h := i*0.069
		lock(Vector3(0.13,0.285+h,0.405-h),Vector3(0.45,0.385+h,0.4-h),
			Vector3(0.57,0.12+h,0.18-h),Vector3(0.52,-0.17+h,0.11-h),0.113,0.097,0.94,18)
	# Keep a broken fringe silhouette with a longer centre lock.
	for i in 5:
		var tip: Vector3 = [Vector3(-0.50,0.046,0.31),Vector3(-0.37,0.056,0.45),
			Vector3(-0.251,0.025,0.48),Vector3(-0.054,-0.009,0.49),Vector3(0.162,0.046,0.44)][i]
		var t := i/4.0
		lock(Vector3(0.16+0.06*t,0.415,0.29),Vector3(-0.24+t*0.78,0.52-0.11*t,0.46),
			Vector3(tip.x+0.241,tip.y+0.057,0.55),tip,
			[0.096,0.12,0.131,0.115,0.101][i],[0.111,0.149,0.174,0.16,0.134][i],
			[0.88,1.04,0.93,1.02,0.90][i],24,true)

