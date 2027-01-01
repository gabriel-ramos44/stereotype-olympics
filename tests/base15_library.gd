extends "res://tests/base15_motion.gd"
## Validate a baked scene, including all optional parts. Pass -- <scene_id>.
const Materials = preload("res://tools/base15_textures.gd")
const Look = preload("res://scripts/characters/base15_appearance.gd")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var id := "surfer15" if args.is_empty() else args[0]
	assert(id.is_valid_identifier())
	var scene := load("res://assets/characters/"+id+".tscn") as PackedScene
	assert(scene != null)
	var actor := scene.instantiate()
	root.add_child(actor)
	sk = actor.get_node("Scene/Root/Skeleton3D")
	var body: MeshInstance3D = sk.get_node("Body")
	skin = body.skin
	var look: Look = actor.get("appearance")
	assert(look.skin_texture and look.clean_face_texture and look.expression_atlas and look.mouth_atlas)
	var base := MODEL.instantiate()
	var donor: MeshInstance3D = base.get_node("Scene/Root/Skeleton3D/Body")
	var original := donor.mesh.surface_get_arrays(0)
	var exposed := body.mesh.surface_get_arrays(0)
	for channel in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
		assert(original[channel] == exposed[channel],"Changed shared body mapping")
	var recipe := "res://tools/characters/"+id+".json"
	var profile: String = JSON.parse_string(FileAccess.get_file_as_string(recipe)).profile
	if look.limbs:
		check_donor_hands(look.limbs.surface_get_arrays(0))
	else:
		check_exposed_limbs(original,exposed,profile=="short")
	var pieces := look.parts()
	pieces["Body"] = body.mesh
	var triangles := 0
	for label in pieces:
		var node: MeshInstance3D = sk.get_node(label)
		assert(node.mesh == pieces[label] and node.skin == skin and node.skeleton == body.skeleton)
		for surface in node.mesh.get_surface_count():
			var data := node.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
			triangles += (verts.size() if indices.is_empty() else indices.size())/3
			points.append_array(verts)
			joints.append_array(data[Mesh.ARRAY_BONES])
			weights.append_array(data[Mesh.ARRAY_WEIGHTS])
	assert(joints.size() == points.size()*4 and weights.size() == joints.size())
	for i in points.size():
		var sum := 0.0
		for k in range(i*4,i*4+4):
			assert(joints[k] >= 0 and joints[k]<skin.get_bind_count() and weights[k]>=0.0)
			sum += weights[k]
		assert(absf(sum-1.0)<0.001)
	var player: AnimationPlayer = actor.get_node("AnimationPlayer")
	var clips := player.get_animation_list()
	assert(clips.size()>=43)
	for clip in clips:
		player.play(clip)
		for phase in [0.0,0.5,0.95]:
			player.seek(player.current_animation_length*phase,true)
			for p in deform():
				assert(p.is_finite() and p.length()<20.0,clip)
	# Exercise optional slots with a stand-in mesh, without changing the source resource.
	var variant := Look.new()
	var full := donor.mesh
	variant.footwear = full
	variant.accessories.append(full)
	variant.dress(donor)
	assert(donor.mesh == full and not donor.has_node("../Hair"))
	for slot in ["Footwear","Accessory0"]:
		var piece: MeshInstance3D = donor.get_node("../"+slot)
		assert(piece.mesh == full and piece.skin == donor.skin)
	base.free()
	assert(Materials.material(Materials.Finish.METAL).metallic>0.8)
	assert(Materials.material(Materials.Finish.LEATHER).roughness<Materials.material(Materials.Finish.CLOTH).roughness)
	print("PASS ",id," ",triangles," triangles / ",clips.size()," clips / ",pieces.keys())
	print("TEST_RESULT: PASS")
	quit()

# Whole-surface outfits bring their own hands. Each side needs a palm, a thumb
# and fingers, and the body must not keep a second pair underneath.
func check_donor_hands(limbs: Array) -> void:
	var found := {}
	for i in limbs[Mesh.ARRAY_BONES].size():
		if limbs[Mesh.ARRAY_WEIGHTS][i]>0.5:
			var bone := String(skin.get_bind_name(limbs[Mesh.ARRAY_BONES][i]))
			found[bone] = found.get(bone,0)+1
	for side in ["Left","Right"]:
		for part in ["Hand","HandThumb1","HandIndex2"]:
			assert(found.get(side+part,0)>20,"Missing donor "+side+part)
	var body: Array = sk.get_node("Body").mesh.surface_get_arrays(0)
	for index in body[Mesh.ARRAY_INDEX]:
		for k in range(index*4,index*4+4):
			if body[Mesh.ARRAY_WEIGHTS][k]>0.5:
				assert(not "Hand" in String(skin.get_bind_name(body[Mesh.ARRAY_BONES][k])),"Duplicated hand")

# Test the serialized indices independently of the generator. A vertex can
# survive on one triangle while its neighbour is missing from the thumb.
func check_exposed_limbs(original: Array, exposed: Array, short_sleeves: bool) -> void:
	var required := PackedByteArray()
	var joints_in: PackedInt32Array = original[Mesh.ARRAY_BONES]
	var influences: PackedFloat32Array = original[Mesh.ARRAY_WEIGHTS]
	required.resize(original[Mesh.ARRAY_VERTEX].size())
	for i in required.size():
		var start := i*4
		var strongest := start
		for j in range(start+1,start+4):
			if influences[j] > influences[strongest]:
				strongest = j
		var bone := String(skin.get_bind_name(joints_in[strongest]))
		var bare := bone.ends_with("ForeArm") or bone.ends_with("Foot") or bone.ends_with("Toes")
		required[i] = int("Hand" in bone or (short_sleeves and bare))
	var kept := {}
	var idx: PackedInt32Array = exposed[Mesh.ARRAY_INDEX]
	for i in range(0,idx.size(),3):
		kept[Vector3i(idx[i],idx[i+1],idx[i+2])] = true
	idx = original[Mesh.ARRAY_INDEX]
	for i in range(0,idx.size(),3):
		var tri := Vector3i(idx[i],idx[i+1],idx[i+2])
		if required[tri.x] or required[tri.y] or required[tri.z]:
			assert(kept.has(tri),"Missing exposed limb triangle %s" % tri)
