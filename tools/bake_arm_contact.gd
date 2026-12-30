extends SceneTree
## Run headless after changing the source animation or character proportions.
const IK = preload("res://scripts/characters/arm_ik.gd")
const MODEL = preload("res://assets/reanimated-char/character-medium.glb")
const OUTPUT := "res://assets/characters/idle_tired_arm.res"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var model := MODEL.instantiate()
	root.add_child(model)
	var player: AnimationPlayer = model.find_child("AnimationPlayer",true,false)
	var rig: Skeleton3D = model.find_child("Skeleton3D",true,false)
	var pose: Animation = player.get_animation("Idle Tired").duplicate()
	preload("res://scripts/character_animations.gd").relax_fingers(pose,rig,false)
	var library := AnimationLibrary.new()
	library.add_animation("pose",pose)
	player.add_animation_library("contact",library)
	var correction := bake(player,rig,"contact/pose","Left")
	model.free()
	quit(ResourceSaver.save(correction,OUTPUT,ResourceSaver.FLAG_COMPRESS))

func position(rig: Skeleton3D, joint: String) -> Vector3:
	return rig.get_bone_global_pose(rig.find_bone(joint)).origin

# Support planes tangent to the thigh and shin capsules. Use the same
# outward direction for all probes so that the hand moves as a unit.
func clearance(rig: Skeleton3D, side: String, outward: Vector3, shift: Vector3) -> float:
	var knee := position(rig,side+"Leg")
	var hip := position(rig,side+"UpLeg")
	var ankle := position(rig,side+"Foot")
	var push := 0.0
	for digit in ["Thumb2","Index1","Index2","Index3"]:
		var point := position(rig,side+"Hand"+digit)+shift
		var radius := 0.055 if digit == "Thumb2" else 0.085
		for end in [hip,ankle]:
			var axis := Geometry3D.get_closest_point_to_segment(point,knee,end)
			var leg_radius := 0.15 if end == hip else 0.145
			var offset := point-axis
			var lateral := offset.slide(outward).length_squared()
			var limit := (radius+leg_radius)*(radius+leg_radius)
			if lateral < limit and offset.length_squared() < limit:
				push = maxf(push,sqrt(limit-lateral)-offset.dot(outward))
	return push

func bake(player: AnimationPlayer, rig: Skeleton3D, source: String, side: String) -> Animation:
	var clip := player.get_animation(source)
	var result := Animation.new()
	result.length = clip.length
	var joints := PackedInt32Array()
	for suffix in ["Arm","ForeArm","Hand"]:
		var joint: String = side+suffix
		joints.append(rig.find_bone(joint))
		var track := result.add_track(Animation.TYPE_ROTATION_3D)
		for i in clip.get_track_count():
			var path := clip.track_get_path(i)
			if clip.track_get_type(i) == Animation.TYPE_ROTATION_3D and path.get_concatenated_subnames() == joint:
				result.track_set_path(track,path)
				break
		assert(not result.track_get_path(track).is_empty())
	var count := ceili(clip.length*30.0)
	player.play(source,0.0)
	for sample in count:
		var time := clip.length*sample/count
		player.seek(time,true)
		player.advance(0.0)
		var palm := rig.get_bone_global_pose(joints[2])
		var elbow := rig.get_bone_global_pose(joints[1]).origin
		var outward := Vector3(1 if side == "Left" else -1,0.65,1.65).normalized()
		var knee := position(rig,side+"Leg")
		var anchor := Vector3(0.15 if side == "Left" else -0.15,0.015,0.10)
		var shift := knee+anchor-position(rig,side+"HandIndex2")
		var push := clearance(rig,side,outward,shift)
		IK.solve_arm(rig,side,palm.origin+shift+outward*push,elbow+Vector3.UP*0.04,0.999)
		IK.set_global_basis(rig,joints[2],palm.basis)
		for track in joints.size():
			result.rotation_track_insert_key(track,time,rig.get_bone_pose_rotation(joints[track]))
	for track in joints.size():
		result.rotation_track_insert_key(track,clip.length,result.track_get_key_value(track,0))
	return result
