extends "res://tests/base15_motion.gd"
## godot --headless --script tests/surfer15_motion.gd
const SURFER = preload("res://assets/characters/surfer15.tscn")

func check_hair(hair: ArrayMesh, body: ArrayMesh) -> void:
	var cut := hair.generate_triangle_mesh()
	var skull := body.generate_triangle_mesh()
	# In front of each ear and across the nape, hair should cover skin.
	for point in [Vector3(0.9,3.22,0.13),Vector3(-0.9,3.22,0.13),Vector3(0,3.12,-0.9)]:
		var end := Vector3(0,point.y,0)
		var skin_hit := skull.intersect_segment(point,end)
		var hair_hit := cut.intersect_segment(point,end)
		assert(not skin_hit.is_empty() and not hair_hit.is_empty())
		assert(point.distance_to(hair_hit.position)<point.distance_to(skin_hit.position))
	# The shader samples fibers along V. Compare that direction with the
	# baked tangent on longitudinal edges of the visible strips.
	var data := hair.surface_get_arrays(0)
	var pos: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var tangents: PackedFloat32Array = data[Mesh.ARRAY_TANGENT]
	var idx: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var samples := 0
	var aligned := 0
	for i in idx.size():
		var a := idx[i]
		var b := idx[i+1 if i%3!=2 else i-2]
		if uv[a].x != uv[b].x or uv[b].y<=uv[a].y or absf(uv[a].x)>0.7:
			continue
		if data[Mesh.ARRAY_COLOR][a].a == 0.0:
			continue
		var t := Vector3(tangents[a*4],tangents[a*4+1],tangents[a*4+2])
		samples += 1
		if t.dot(pos[a].direction_to(pos[b])) > 0.9:
			aligned += 1
	assert(samples>0 and aligned>samples*0.95)

func run() -> void:
	var model := SURFER.instantiate()
	root.add_child(model)
	sk = model.get_node("Scene/Root/Skeleton3D")
	var body: MeshInstance3D = sk.get_node("Body")
	check_hair(sk.get_node("Hair").mesh,body.mesh)
	var player: AnimationPlayer = model.get_node("AnimationPlayer")
	skin = body.skin
	# The hands come from the donor limbs, checked in base15_library.gd.
	assert(sk.get_node("Limbs").mesh==model.appearance.limbs)
	var edges := PackedInt32Array()
	var starts := PackedInt32Array()
	var head := sk.find_bone("Head")
	for label in ["Shirt","Shorts","Hair"]:
		var part: MeshInstance3D = sk.get_node(label)
		assert(part.skin == skin)
		var data := part.mesh.surface_get_arrays(0)
		var offset := points.size()
		starts.append(offset)
		for index in data[Mesh.ARRAY_INDEX]:
			edges.append(offset+index)
		points.append_array(data[Mesh.ARRAY_VERTEX])
		joints.append_array(data[Mesh.ARRAY_BONES])
		weights.append_array(data[Mesh.ARRAY_WEIGHTS])
		for i in range(offset,points.size()):
			var total := 0.0
			for k in range(4*i,4*i+4):
				total += weights[k]
				if weights[k] > 0.0:
					var name := String(skin.get_bind_name(joints[k]))
					assert(not "Hand" in name and not "Foot" in name)
					if label == "Hair":
						assert(joints[k] == head)
			assert(absf(total-1.0)<0.001)
	starts.append(points.size())
	var peak := [0.0,0.0,0.0]
	var detail := ["","",""]
	var clips := player.get_animation_list()
	assert(clips.size() >= 43)
	for clip in clips:
		player.play(clip)
		var start: PackedVector3Array
		var motion := [0.0,0.0,0.0]
		for sample in 9:
			player.seek(player.current_animation_length*sample/8.0,true)
			var pose := deform()
			if sample == 0:
				start = pose
			for piece in 3:
				for i in range(starts[piece],starts[piece+1],13):
					motion[piece] = maxf(motion[piece],start[i].distance_to(pose[i]))
			for j in range(0,edges.size(),3):
				for k in 3:
					var a := edges[j+k]
					var b := edges[j+(k+1)%3]
					var piece := int(a>=starts[1])+int(a>=starts[2])
					var stretch := pose[a].distance_to(pose[b])-points[a].distance_to(points[b])
					if stretch > peak[piece]:
						peak[piece] = stretch
						detail[piece] = "%s %s %s" % [clip,points[a],points[b]]
		for displacement in motion:
			assert(displacement > 0.0001,clip)
	print(clips.size()," clips. Peak extensions (shirt, shorts, hair): ",peak," ",detail)
	# Sleeves and hems are joined to the skin, so they stretch instead of opening.
	# Peaks of 0.218 and 0.225 were inspected in Death 01 and Slide Exit.
	assert(peak[0] < 0.24 and peak[1] < 0.24,"Cloth overstretched")
	assert(peak[2] < 0.001)
	print("TEST_RESULT: PASS")
	quit()
