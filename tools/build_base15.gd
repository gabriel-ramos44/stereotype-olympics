extends SceneTree
## godot --headless --script tools/build_base15.gd
## Work in the animation rig's unscaled coordinates (3.8 units tall).
const SOURCE := "res://assets/characters/base15_source.glb"
const RIG = preload("res://assets/reanimated-char/character-medium.glb")
const OUTPUT := "res://assets/characters/base15.scn"
const ANKLE_Z := -0.018
const FOOT_LENGTH_SCALE := 0.79
var points: PackedVector3Array
var indices: PackedInt32Array
var neighbors: Array[PackedInt32Array] = []
var skeleton: Skeleton3D

func _initialize() -> void:
	call_deferred("build")

func build() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(SOURCE, state) != OK:
		quit(1)
		return
	var source := doc.generate_scene(state)
	var input: MeshInstance3D = source.find_children("*", "MeshInstance3D", true, false)[0]
	var data := input.mesh.surface_get_arrays(0)
	points = data[Mesh.ARRAY_VERTEX]
	indices = data[Mesh.ARRAY_INDEX]
	assert(points.size() == 7502 and indices.size() == 45000)
	var bounds := input.mesh.get_aabb()
	var center := bounds.get_center()
	center.y = bounds.position.y
	for i in points.size():
		points[i] = (points[i] - center) * (3.8 / bounds.size.y)
	source.free()
	refine()
	var rig := RIG.instantiate()
	skeleton = rig.find_child("Skeleton3D", true, false)
	var result := Node3D.new()
	result.name = "Base15"
	root.add_child(result)
	var parent := result
	for label in ["Scene", "Root"]:
		var node := Node3D.new()
		node.name = label
		parent.add_child(node)
		node.owner = result
		parent = node
	for child in skeleton.get_children():
		child.free()
	skeleton.owner = null
	skeleton.reparent(parent, false)
	skeleton.owner = result
	rig.free()
	var body := MeshInstance3D.new()
	body.name = "Body"
	skeleton.add_child(body)
	body.owner = result
	body.skin = fit_rig()
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals()
	paint_weights(data)
	data = preload("res://tools/base15_uv.gd").unwrap(data,0.0055,true)
	const Geometry = preload("res://tools/base15_geometry.gd")
	Geometry.deform(data,Geometry.silhouette)
	const Mask = preload("res://tools/base15_mask.gd")
	var mask := Mask.new(data,body.skin)
	var pinned := mask.pins(Mask.HAND | Mask.FOREARM)
	for i in pinned.size():
		pinned[i] = 1-pinned[i]
	Geometry.deform(data,Geometry.thumb,pinned)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	body.mesh = mesh
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	result.add_child(player)
	player.owner = result
	calibrate_feet(player,body.skin)
	result.set_script(preload("res://scripts/characters/base15_animation.gd"))
	var packed := PackedScene.new()
	var err := packed.pack(result)
	if err == OK:
		err = ResourceSaver.save(packed, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	result.free()
	quit(err)

func calibrate_feet(player: AnimationPlayer, skin: Skin) -> void:
	# The original sandals have an upturned toe. Bind the flat scan to the
	# planted pose as one rigid sole, retaining relative toe flex in other clips.
	var source := RIG.instantiate()
	var library := AnimationLibrary.new()
	library.add_animation("Idle", source.get_node("AnimationPlayer").get_animation("Idle"))
	player.add_animation_library("",library)
	player.play("Idle")
	player.advance(0.0)
	for side in ["Left","Right"]:
		var foot := skeleton.find_bone(side+"Foot")
		var pivot := skeleton.get_bone_global_rest(foot).origin
		var planted := skeleton.get_bone_global_pose(foot).origin
		planted.y = pivot.y + 0.012
		var contact := Transform3D(Basis.IDENTITY, planted-pivot)
		for joint in [foot,skeleton.find_bone(side+"Toes")]:
			skin.set_bind_pose(joint,skeleton.get_bone_global_pose(joint).affine_inverse()*contact)
	player.stop()
	player.remove_animation_library("")
	skeleton.reset_bone_poses()
	source.free()

func refine() -> void:
	neighbors.resize(points.size())
	for i in range(0, indices.size(), 3):
		for k in 3:
			var a := indices[i+k]
			var b := indices[i+(k+1)%3]
			neighbors[a].append(b)
	# Alternating shrink/inflate passes smooth the scan without erasing the digits.
	for step in [0.48, -0.46, 0.48, -0.46, 0.36]:
		var next := points.duplicate()
		for i in points.size():
			var p := points[i]
			var mean := Vector3.ZERO
			for j in neighbors[i]:
				mean += points[j]
			var detail := p.y < 0.27 or (absf(p.x) > 0.6 and p.y < 1.55) or (p.y > 2.8 and absf(p.x) > 0.53)
			next[i] = p.lerp(mean / neighbors[i].size(), step * (0.22 if detail else 1.0))
		points = next
	for i in points.size():
		var p := points[i]
		# Flatten the contact patch and soften the knee transition.
		p.y *= smoothstep(0.012, 0.065, p.y)
		points[i] = shape_leg(p)

# Scale around the planted ankle, not the origin of the character. Leave
# the sole on the ground and take most of the width out of the forefoot.
func shape_leg(p: Vector3) -> Vector3:
	if p.y >= 1.0:
		return p
	var side := signf(p.x)
	var foot := 1.0-smoothstep(0.22,0.42,p.y)
	var leg := 1.0-smoothstep(0.78,1.0,p.y)
	var axis := side*lerpf(0.36,0.315,smoothstep(0.30,0.86,p.y))
	var toes := smoothstep(0.0,0.42,p.z)*foot
	p.x = axis+(p.x-axis)*(1.0-0.12*leg-0.05*foot-0.055*toes)
	p.x -= side*0.034*toes
	p.z = ANKLE_Z+(p.z-ANKLE_Z)*lerpf(1.0-0.11*leg,FOOT_LENGTH_SCALE,foot)
	p.y *= 1.0-0.15*toes-0.04*foot
	return p

func sole_depth(z: float) -> float:
	return ANKLE_Z+(z-ANKLE_Z)*FOOT_LENGTH_SCALE

func normals() -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(points.size())
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var n := (points[indices[i+2]]-a).cross(points[indices[i+1]]-a)
		for k in 3:
			out[indices[i+k]] += n
	for i in out.size():
		out[i] = out[i].normalized()
	return out

func move_joint(label: String, target: Vector3) -> void:
	var id := skeleton.find_bone(label)
	var local := skeleton.get_bone_rest(id)
	local.origin = skeleton.get_bone_global_rest(skeleton.get_bone_parent(id)).affine_inverse() * target
	skeleton.set_bone_rest(id, local)

func fit_rig() -> Skin:
	# Keep rest axes and pelvis tracks identical to the animation library.
	move_joint("Head", Vector3(0,2.64,0))
	for side in ["Left", "Right"]:
		var s := 1.0 if side == "Left" else -1.0
		move_joint(side+"UpLeg", Vector3(s*0.257,1.30,0.035))
		move_joint(side+"Leg", Vector3(s*0.314,0.805,0.035))
		move_joint(side+"Foot", Vector3(s*0.36,0.20,ANKLE_Z))
		move_joint(side+"Toes", Vector3(s*0.36,0.07,sole_depth(0.30)))
		move_joint(side+"Arm", Vector3(s*0.435,2.32,0))
		move_joint(side+"ForeArm", Vector3(s*0.923,2.28,-0.012))
		move_joint(side+"Hand", Vector3(s*1.375,2.24,0.028))
	skeleton.reset_bone_poses()
	skeleton.force_update_all_bone_transforms()
	# Lower the arms only for binding. The game still plays its T-rest clips.
	for side in ["Left", "Right"]:
		var s := 1.0 if side == "Left" else -1.0
		for pair in [["Arm","ForeArm",Vector3(s*0.265,-0.41,0.012)],
				["ForeArm","Hand",Vector3(s*0.17,-0.39,0.16)],
				["Hand","HandIndex1",Vector3(s*0.04,-0.32,0.14)]]:
			var id := skeleton.find_bone(side+pair[0])
			var pose := skeleton.get_bone_global_pose(id)
			var axis := skeleton.get_bone_global_pose(skeleton.find_bone(side+pair[1])).origin-pose.origin
			pose.basis = Basis(Quaternion(axis.normalized(),pair[2].normalized())) * pose.basis
			skeleton.set_bone_global_pose(id,pose)
			skeleton.force_update_all_bone_transforms()
	var skin := Skin.new()
	for i in skeleton.get_bone_count():
		skin.add_named_bind(skeleton.get_bone_name(i),skeleton.get_bone_global_pose(i).affine_inverse())
	skeleton.reset_bone_poses()
	skeleton.force_update_all_bone_transforms()
	return skin

func blend(weights: Dictionary, name: String, amount: float) -> void:
	if amount <= 0.0:
		return
	if amount >= 1.0:
		weights.clear()
	for key in weights:
		weights[key] *= 1.0-amount
	weights[skeleton.find_bone(name)] = amount

func initial_weights(p: Vector3, on_arm: bool) -> Dictionary:
	var side := "Left" if p.x > 0 else "Right"
	var x := absf(p.x)
	var y := p.y
	var w := {}
	blend(w,"Hips",1.0)
	if y < 1.57:
		var split := smoothstep(0.0,0.19,x)
		blend(w,side+"UpLeg",1.0-smoothstep(1.05+0.14*split,1.33+0.20*split,y))
		blend(w,side+"Leg",1.0-smoothstep(0.65,0.98,y))
		blend(w,side+"Foot",1.0-smoothstep(0.12,0.37,y))
		blend(w,side+"Toes",smoothstep(sole_depth(0.235),sole_depth(0.45),p.z)*(1.0-smoothstep(0.19,0.31,y)))
	blend(w,"Spine",smoothstep(1.39,1.70,y))
	blend(w,"Chest",smoothstep(1.71,2.0,y))
	blend(w,"UpperChest",smoothstep(1.97,2.25,y))
	blend(w,"Neck",smoothstep(2.36,2.55,y))
	blend(w,"Head",smoothstep(2.51,2.625,y))
	if y > 1.0 and y < 2.55:
		var edge := clampf(0.46+(2.0-y)*0.245,0.39,0.60)
		# Blend across the arm-side fold above the flood-fill boundary.
		# This keeps the inner elbow attached to the arm during deep flexion.
		if y>=2.0:
			edge -= 0.115*(1.0-smoothstep(2.0,2.19,y))
		var arm := 1.0 if on_arm else smoothstep(edge-0.06,edge+0.055,x)
		if y > 2.0:
			blend(w,side+"Shoulder",smoothstep(0.19,0.45,x)*smoothstep(2.0,2.32,y))
		blend(w,side+"Arm",arm)
		blend(w,side+"ForeArm",arm*(1.0-smoothstep(1.77,2.06,y)))
		blend(w,side+"Hand",arm*(1.0-smoothstep(1.42,1.62,y)))
		if x > 0.58 and y < 1.47:
			var thumb := 1.0-smoothstep(0.72,0.82,x)
			blend(w,side+"HandThumb1",thumb*(1.0-smoothstep(1.32,1.47,y)))
			blend(w,side+"HandIndex1",(1.0-thumb)*(1.0-smoothstep(1.22,1.37,y)))
			blend(w,side+"HandIndex2",(1.0-thumb)*(1.0-smoothstep(1.10,1.21,y)))
	return w

# The hands overlap the hips in projection. Follow mesh edges from the
# palms up to a plane below the armpits, where the arms are still separate.
func arm_vertices() -> PackedByteArray:
	var flags := PackedByteArray()
	flags.resize(points.size())
	var stack: Array[int] = []
	for i in points.size():
		if absf(points[i].x)>0.85 and points[i].y<1.60:
			stack.append(i)
	while not stack.is_empty():
		var i: int = stack.pop_back()
		if flags[i] or points[i].y>=2.0:
			continue
		assert(absf(points[i].x)>0.40 and points[i].y>1.0,"Arm selection reached the trunk")
		flags[i] = 1
		for j in neighbors[i]:
			stack.append(j)
	return flags

func paint_weights(data: Array) -> void:
	var field: Array[Dictionary] = []
	var arms := arm_vertices()
	for i in points.size():
		field.append(initial_weights(points[i],arms[i] != 0))
	# Diffuse along actual edges so a hand cannot pull the adjacent thigh.
	for iteration in 14:
		var next: Array[Dictionary] = []
		for i in points.size():
			# Widen the transition under raised shoulders without softening fingers.
			var p := points[i]
			if iteration >= 4 and (p.y < 1.70 or p.y > 2.48 or absf(p.x) > 0.82):
				next.append(field[i])
				continue
			var w := {}
			for j in neighbors[i]:
				for k in field[j]:
					w[k] = w.get(k,0.0)+0.55*field[j][k]/neighbors[i].size()
			for k in field[i]:
				w[k] = w.get(k,0.0)+0.45*field[i][k]
			next.append(w)
		field = next
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for w in field:
		var keys := w.keys()
		keys.sort_custom(func(a,b): return w[a] > w[b])
		var total := 0.0
		for k in mini(4,keys.size()):
			total += w[keys[k]]
		for k in 4:
			bones.append(keys[k] if k < keys.size() else 0)
			weights.append(w[keys[k]]/total if k < keys.size() else 0.0)
	data[Mesh.ARRAY_BONES] = bones
	data[Mesh.ARRAY_WEIGHTS] = weights
