extends "res://tools/characters/long.gd"

func _init() -> void:
	neck_cut = 2.50
	wrist_floor = 1.03
	waist_cut = 1.34
	shoe_cut = 0.28

func dress(outfit: Outfit) -> void:
	# Shape the outfit copy in bind space without moving joints or changing UVs.
	var verts: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var v := verts[i]
		var trunk := 1.0-smoothstep(0.46,0.61,absf(v.x))
		var waist := exp(-pow((v.y-1.82)/0.24,2))
		var hip := exp(-pow((v.y-1.36)/0.21,2))
		var shoulder := exp(-pow((v.y-2.32)/0.18,2))
		v.x *= 1.0+trunk*(0.065*hip-0.10*waist-0.055*shoulder)
		v.z *= 1.0+trunk*(0.04*hip-0.055*waist+0.07*exp(-pow((v.y-2.16)/0.15,2)))
		# Keep the chest under the blouse while retaining the full neck ring.
		if v.z>0.0:
			v.z *= 1.0-0.39*trunk*smoothstep(2.04,2.18,v.y)*(1.0-smoothstep(2.34,2.50,v.y))
		verts[i] = v
	body[Mesh.ARRAY_VERTEX] = verts
	var kept := PackedInt32Array()
	for i in range(0,triangles.size(),3):
		var p := Vector3.ZERO
		for k in 3:
			p += source_points[triangles[i+k]]/3.0
		if p.y>1.06 and p.y<1.49 and absf(p.x)>0.48:
			continue
		kept.append_array(triangles.slice(i,i+3))
	triangles = kept
	super.dress(outfit)

func add_collar(surface: SurfaceTool) -> void:
	super.add_collar(surface)
	# Bridge the open front of the collar into the neckline and placket.
	var last := PackedVector3Array()
	for row in 10:
		var t := row/9.0
		var arc := PackedVector3Array()
		for i in 25:
			var a := lerpf(-1.15,1.15,i/24.0)
			arc.append(Vector3((0.27+0.07*t)*sin(a),2.495-0.28*t,(0.175+0.15*t-0.096*pow(t,4))*cos(a)))
			if row>0 and i>0:
				for v in [last[i-1],last[i],arc[i],arc[i],arc[i-1],last[i-1]]:
					surface.add_vertex(v)
		last = arc
	# Round the two front leaves over the blouse.
	for s in [-1.0,1.0]:
		var prev := PackedVector3Array()
		for j in 15:
			var t := j/14.0
			var half_width := 0.14*sqrt(1.0-pow(t,3))
			var ring := PackedVector3Array()
			for k in 20:
				var a := TAU*k/20.0
				var x := 0.14+0.04*t+half_width*cos(a)
				var y := 2.491-0.183*t+0.12*(x-0.14)
				var z := 0.182+0.117*t-0.85*x*x+0.028*sin(a)-0.036*maxf(0.0,-sin(a))
				ring.append(Vector3(s*x,y,z))
			if j>0:
				for k in 20:
					var n := (k+1)%20
					var face := [prev[k],prev[n],ring[k],ring[k],prev[n],ring[n]]
					if s>0: face.reverse()
					for v in face: surface.add_vertex(v)
			prev = ring

func cuff_distance(p: Vector3) -> float:
	return p.y-1.535-0.32*(absf(p.x)-0.746)

func fit(p: Vector3) -> Vector3:
	var x := absf(p.x)
	var sleeve := smoothstep(0.45,0.56,x)*smoothstep(1.35,1.52,p.y)
	var wrist := sleeve*(1.0-smoothstep(1.59,2.13,p.y))
	var calf := 1.0-smoothstep(0.45,1.29,p.y)
	var collar := smoothstep(2.35,2.51,p.y)*(1.0-smoothstep(0.22,0.36,x))
	p.x *= 1.0+0.08*sleeve+0.04*wrist-0.24*collar
	p.x += signf(p.x)*0.044*calf
	p.z -= 0.102+0.025*calf-0.047*sleeve
	p.z *= 1.0-0.18*collar
	if p.z>0:
		p.z += 0.052*smoothstep(2.17,2.36,p.y)*(1.0-smoothstep(0.21,0.38,x))
	p.y += 0.066*wrist+0.04*smoothstep(1.94,2.34,p.y)-0.06*collar
	return p
