extends "res://tools/explorer15_hair.gd"

func front_line(_phi: float, angle: float) -> float:
	return 0.30 - 0.10*smoothstep(0.0,0.8,angle)

func crown() -> void:
	for s in [-1.0,1.0]:
		for i in 5:
			var z := 0.28-i*0.127
			lock(Vector3(-s*0.035,0.48,z),Vector3(s*0.26,0.68,z+0.04),
				Vector3(s*0.61,0.31,z),Vector3(s*0.49,-0.12,z-0.11),0.13,0.117,0.98,20)
		for i in 4:
			var h := i*0.065
			lock(Vector3(-s*0.074,0.30+h,0.39-h),Vector3(s*0.14,0.61+h,0.59-h),
				Vector3(s*0.32,0.08+h,0.59-h),Vector3(s*(0.5+h*0.18),0.06+h,0.29-h),
				0.094,0.118,0.92+0.045*sin(i*2.0),24,true)
