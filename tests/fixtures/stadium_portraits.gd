extends SceneTree

const Appearance = preload("res://scripts/characters/character_appearance.gd")
const Pose = preload("res://scripts/characters/facial_pose.gd")
const Daylight = preload("res://scripts/characters/daylight_appearance.gd")
const Hands = preload("res://tools/portrait_hands.gd")

func _initialize() -> void:
	call_deferred("run")

func capture(id: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://tests/portraits-" + id + ".png") == OK)

func check_occlusion(body: Array, hair: Array, shoes: Array) -> void:
	var peak := Vector3.ZERO
	for c: Color in body[Mesh.ARRAY_COLOR]:
		peak.x = maxf(peak.x, 1.0-c.g)
	for c: Color in hair[Mesh.ARRAY_COLOR]:
		peak.y = maxf(peak.y, c.r-c.g)
	assert(shoes[Mesh.ARRAY_TEX_UV2] != null, "Run tools/bake_character_ao.gd after rebuilding the models")
	for uv: Vector2 in shoes[Mesh.ARRAY_TEX_UV2]:
		peak.z = maxf(peak.z, uv.x)
	for axis in 3:
		assert(peak[axis] > 0.1 and peak[axis] <= 0.55, "Missing or excessive baked occlusion")

func run() -> void:
	var stage = preload("res://scenes/festival_stadium.tscn").instantiate()
	root.add_child(stage)
	var actors := stage.find_children("*", "CharacterBody3D", false, false)
	assert(actors.size() == 1)
	var suited = stage.get_node("salaryman15")
	var suit_anim: AnimationPlayer = suited.get_node("AnimationPlayer")
	assert(suit_anim.current_animation=="menu/pose")
	assert(suited.get_node("Scene/Root/Skeleton3D/Shirt").mesh==suited.appearance.shirt)
	suited.blink.stop()
	var surfer = stage.get_node("Surfer15")
	var surfer_rig: Skeleton3D = surfer.get_node("Scene/Root/Skeleton3D")
	var surfer_player: AnimationPlayer = surfer.get_node("AnimationPlayer")
	assert(surfer_player.current_animation == "menu/pose")
	assert(surfer_rig.get_node("Body").mesh == surfer.appearance.exposed_body)
	for part in ["Hair","Shirt","Shorts"]:
		var piece: MeshInstance3D = surfer_rig.get_node(part)
		assert(piece.skin == surfer_rig.get_node("Body").skin)
		assert(piece.mesh == surfer.appearance.get(part.to_lower()))
	assert(not surfer_rig.has_node("Footwear"))
	var track: ShaderMaterial = stage.get_node("RunningTrack").mesh.material
	var soles: PackedVector4Array = track.get_shader_parameter("footprints")
	assert(soles.size() == 6)
	var barefoot: MeshInstance3D = surfer_rig.get_node("Body")
	var rest: PackedVector3Array = barefoot.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	surfer_player.pause()
	for phase in [0.0,0.4,0.7,0.9]:
		surfer_player.seek(surfer_player.current_animation_length*phase,true)
		surfer_rig.force_update_all_bone_transforms()
		await RenderingServer.frame_post_draw
		var posed_feet: PackedVector3Array = barefoot.bake_mesh_from_current_skeleton_pose().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for foot in 2:
			# Check actual contact, since the toe pivot is behind the toe tips.
			var sole := soles[4+foot]
			var low := Vector2(INF,INF)
			var high := -low
			for v in rest.size():
				if rest[v].y > 0.005 or (rest[v].x < 0) != (foot == 1):
					continue
				var point := barefoot.to_global(posed_feet[v])
				assert(absf(point.y) < 0.005)
				var delta := Vector2(point.x-sole.x,point.z-sole.y)
				var axis := Vector2(sole.z,sole.w)
				var local := Vector2(delta.dot(axis),delta.cross(axis))
				low = low.min(local)
				high = high.max(local)
			assert((low+high).length()*0.5 < 0.01)
			assert(high.x-low.x > high.y-low.y)
	surfer.blink.stop()
	suited.position = Vector3(-0.65,0,0)
	suited.rotation_degrees.y = 10
	suit_anim.play("Idle",0.0)
	suit_anim.advance(0.1)
	suit_anim.pause()
	surfer.position = Vector3(0.65,0,0)
	surfer.rotation_degrees.y = -10
	surfer_player.play("Idle",0.0)
	surfer_player.advance(0.1)
	surfer_player.pause()
	var hero = actors[0]
	assert(hero.appearance == preload("res://assets/characters/appearances/india15.res"))
	assert(hero.animator.current_animation == "menu/pose")
	assert(hero.face.material.get_shader_parameter("stadium_light"))
	for label in hero.appearance.parts():
		var part: MeshInstance3D = hero.skeleton.get_node(label)
		assert(part.mesh == hero.appearance.parts()[label])
		assert(part.skin == hero.skeleton.get_node("Body").skin)
	# Retain coverage of the original outfit still available to other games.
	var legacy = preload("res://scripts/actor.gd").new()
	legacy.appearance = preload("res://assets/characters/appearances/indian_hero.tres")
	stage.add_child(legacy)
	legacy.set_physics_process(false)
	var legacy_soles := PackedVector4Array()
	stage.pose_athlete(legacy.animator,legacy.skeleton,hero.animator.get_animation("menu/pose").duplicate(),legacy_soles)
	for actor in [legacy]:
		var mount: BoneAttachment3D = actor.skeleton.find_children("*","BoneAttachment3D",false,false)[0]
		assert(mount.bone_name == "Head")
		assert(mount.get_child(0).mesh == actor.appearance.portrait_hair)
		var hair: ArrayMesh = mount.get_child(0).mesh
		assert(hair.get_surface_count() == 1)
		var hair_material: ShaderMaterial = hair.surface_get_material(0)
		var fibers: Texture2D = hair_material.get_shader_parameter("fiber_map")
		assert(fibers == preload("res://assets/characters/portraits/fibers.res"))
		assert(fibers.get_image().has_mipmaps())
		var body: MeshInstance3D = actor.skeleton.find_children("*","MeshInstance3D",false,false)[0]
		var outfit = actor.appearance.portrait_outfit_mesh
		assert(body.mesh == (outfit if outfit else actor.BODY_MESH))
		assert(body.mesh.get_surface_count() == 1)
		if outfit:
			var detail: Texture2D = actor.appearance.portrait_outfit_detail
			assert(detail != null and detail.get_size() == Vector2(1024,1024))
			assert(actor.face.material.get_shader_parameter("use_detail"))
			var base_count: int = actor.BODY_MESH.surface_get_array_len(0)
			assert(outfit.surface_get_array_index_len(0) > actor.BODY_MESH.surface_get_array_index_len(0))
			var arrays = outfit.surface_get_arrays(0)
			var fingers := base_count-8*Hands.STRIP
			for vertex in range(fingers, outfit.surface_get_array_len(0)):
				var uv: Vector2 = arrays[Mesh.ARRAY_TEX_UV][vertex]
				assert(uv.is_finite() and uv == uv.clamp(Vector2.ZERO,Vector2.ONE))
				assert(arrays[Mesh.ARRAY_NORMAL][vertex].is_normalized())
				var sum_weights := 0.0
				for k in range(vertex*4,vertex*4+4):
					assert(arrays[Mesh.ARRAY_BONES][k] < body.skin.get_bind_count())
					assert(arrays[Mesh.ARRAY_WEIGHTS][k] >= 0.0)
					sum_weights += arrays[Mesh.ARRAY_WEIGHTS][k]
				assert(absf(sum_weights-1.0) < 0.001)
			for phase in [0.0,0.35,0.75]:
				actor.animator.seek(actor.animator.current_animation_length*phase,true)
				actor.skeleton.force_update_all_bone_transforms()
				for foot in 2:
					var side := "Left" if foot == 0 else "Right"
					var rig: Skeleton3D = actor.skeleton
					var ankle := rig.to_global(rig.get_bone_global_pose(rig.find_bone(side+"Foot")).origin)
					var toes := rig.to_global(rig.get_bone_global_pose(rig.find_bone(side+"Toes")).origin)
					var sole := legacy_soles[foot]
					var middle := ankle.lerp(toes,0.5)
					assert(Vector2(middle.x,middle.z).distance_to(Vector2(sole.x,sole.y)) < 0.025)
					assert(Vector2(sole.z,sole.w).dot(Vector2(toes.x-ankle.x,toes.z-ankle.z).normalized()) > 0.98)
				var posed := body.bake_mesh_from_current_skeleton_pose()
				var points: PackedVector3Array = posed.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				for finger in 8:
					var start := fingers+finger*Hands.STRIP
					var tip := points[start+Hands.STRIP-1]
					assert(tip.is_finite() and tip.distance_to(points[start]) < 0.48)
					if finger%4 != 0:
						assert(tip.distance_to(points[start-1]) > 0.025)
		assert(actor.face.material.get_shader_parameter("garment_cut") == actor.appearance.portrait_cut)
		if actor.appearance.portrait_outfit_detail:
			assert(actor.face.material.get_shader_parameter("outfit_detail") == actor.appearance.portrait_outfit_detail)
		var shoes := body.get_node_or_null("../Footwear") as MeshInstance3D
		if actor.appearance.portrait_footwear:
			assert(shoes != null and shoes.mesh == actor.appearance.portrait_footwear)
			assert(shoes.skin == body.skin and shoes.get_node(shoes.skeleton) == actor.skeleton)
			assert(shoes.mesh.get_surface_count() == 1)
			var footwear := shoes.mesh.surface_get_arrays(0)
			check_occlusion(body.mesh.surface_get_arrays(0), hair.surface_get_arrays(0), footwear)
			var ankle_blends := 0
			for v in footwear[Mesh.ARRAY_VERTEX].size():
				var shin: float = footwear[Mesh.ARRAY_WEIGHTS][v*4+1]
				assert(absf(footwear[Mesh.ARRAY_WEIGHTS][v*4]+shin-1.0) < 0.001)
				if footwear[Mesh.ARRAY_VERTEX][v].y < 0.10:
					assert(shin == 0.0)
				if shin > 0.0:
					ankle_blends += 1
			if actor.appearance.portrait_cut == 2:
				assert(ankle_blends > 0)
		else:
			assert(shoes == null)
		actor.face.blink_timer.stop()
		actor.visual.rotation_degrees.y = 0
		actor.position = Vector3.ZERO
		actor.animator.play("Idle", 0.0)
		actor.animator.advance(0.1)
		actor.animator.active = false
		var material: ShaderMaterial = actor.face.material
		assert(material.shader == Daylight.PORTRAIT)
		assert(is_equal_approx(material.get_shader_parameter("fabric_sheen"), actor.appearance.portrait_fabric_sheen))
		assert(material.get_shader_parameter("gold_trim") == actor.appearance.portrait_gold_trim)
		assert(material.get_shader_parameter("skin_texture") == actor.appearance.skin_texture)
		assert(material.get_shader_parameter("expression_atlas") == actor.appearance.expression_atlas)
		assert(material != suited.pose.material)
		assert(material != surfer.pose.material)
		assert(Pose.new(actor.appearance).material.shader == Pose.SHADER)
	legacy.free()
	hero.face.blink_timer.stop()
	hero.position = Vector3.ZERO
	hero.visual.rotation = Vector3.ZERO
	hero.animator.play("Idle",0.0)
	hero.animator.advance(0.1)
	hero.animator.pause()
	assert(hero.face.material != suited.pose.material and hero.face.material != surfer.pose.material)
	var camera := root.get_camera_3d()
	camera.position = Vector3(0, 1.36, 4.2)
	camera.rotation = Vector3.ZERO
	camera.fov = 16.5
	hero.face.material.set_shader_parameter("stadium_light",false)
	await capture("baseline")
	hero.face.material.set_shader_parameter("stadium_light",true)
	await capture("neutral")
	for angle in [75, 155]:
		suited.rotation_degrees.y = angle
		surfer.rotation_degrees.y = angle
		for actor in actors:
			actor.visual.rotation_degrees.y = angle
		await capture("view-%d" % angle)
	for actor in actors:
		actor.visual.rotation = Vector3.ZERO
	suited.rotation = Vector3.ZERO
	suited.face.set_expression(Appearance.FaceExpression.HAPPY)
	actors[0].face.set_mouth(Appearance.Mouth.OPEN)
	surfer.rotation = Vector3.ZERO
	surfer.set_expression(Appearance.FaceExpression.BLINK)
	assert(actors[0].face.material.get_shader_parameter("expression_frame") == actors[0].appearance.neutral_frame)
	assert(suited.face.pose.mouth_shape != Appearance.Mouth.OPEN)
	assert(surfer.pose.material.get_shader_parameter("expression_frame") == surfer.appearance.blink_frame)
	await capture("expressions")
	print("TEST_RESULT: PASS")
	quit()
