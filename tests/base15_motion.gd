extends SceneTree
## godot --headless --script tests/base15_motion.gd
const MODEL = preload("res://assets/characters/base15.scn")
var points: PackedVector3Array
var joints: PackedInt32Array
var weights: PackedFloat32Array
var skin: Skin
var sk: Skeleton3D

func _initialize() -> void:
	create_timer(45.0).timeout.connect(func(): quit(1))
	call_deferred("run")

func deform() -> PackedVector3Array:
	var matrices: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var bone := sk.find_bone(skin.get_bind_name(i))
		assert(bone >= 0)
		matrices.append(sk.get_bone_global_pose(bone)*skin.get_bind_pose(i))
	var result := PackedVector3Array()
	result.resize(points.size())
	for i in points.size():
		var p := Vector3.ZERO
		for j in range(i*4,i*4+4):
			if weights[j] > 0.0:
				p += (matrices[joints[j]]*points[i])*weights[j]
		assert(p.is_finite())
		result[i] = p
	return result

func run() -> void:
	var model := MODEL.instantiate()
	root.add_child(model)
	sk = model.get_node("Scene/Root/Skeleton3D")
	var body: MeshInstance3D = sk.get_node("Body")
	var player: AnimationPlayer = model.get_node("AnimationPlayer")
	skin = body.skin
	var data := body.mesh.surface_get_arrays(0)
	points = data[Mesh.ARRAY_VERTEX]
	joints = data[Mesh.ARRAY_BONES]
	weights = data[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	assert(indices.size() == 45000)
	var sole: Array[int] = []
	for i in points.size():
		var total := 0.0
		var trunk := 0.0
		for j in range(i*4,i*4+4):
			total += weights[j]
			var bone := skin.get_bind_name(joints[j])
			if "Spine" in bone or "Chest" in bone:
				trunk += weights[j]
		assert(absf(total-1.0) < 0.001)
		# In the Base15 A-pose this strip is clear of the hips and armpits.
		# Chest influence here pulls a spike out of the arm during throws.
		if absf(points[i].x) > 0.515 and points[i].y < 1.90:
			assert(trunk < 0.01,"Trunk pulling the forearm at "+str(points[i]))
		if points[i].y < 0.005:
			sole.append(i)
	assert(sole.size() > 12)
	var clips := player.get_animation_list()
	assert(clips.size() >= 43)
	var max_edge := 0.0
	var worst := ""
	for clip in clips:
		player.play(clip)
		var start: PackedVector3Array
		var motion := 0.0
		for sample in 9:
			player.seek(player.current_animation_length*sample/8.0,true)
			var pose := deform()
			if sample == 0:
				start = pose
			if clip == "Idle":
				for i in sole:
					assert(absf(pose[i].y) < 0.04,"Idle sole off ground")
			for i in range(0,points.size(),13):
				motion = maxf(motion,start[i].distance_to(pose[i]))
			for j in range(0,indices.size(),3):
				for k in 3:
					var a := indices[j+k]
					var b := indices[j+(k+1)%3]
					var stretch := pose[a].distance_to(pose[b])-points[a].distance_to(points[b])
					if stretch > max_edge:
						max_edge = stretch
						worst = "%s %s %s" % [clip,points[a],points[b]]
		assert(motion > 0.001,"Static clip: "+clip)
	assert(max_edge < 0.20,"Excessive local stretching: "+worst)
	print(clips.size()," clips, peak edge extension ",max_edge," ",worst)
	print("TEST_RESULT: PASS")
	quit()
