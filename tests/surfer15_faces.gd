extends SceneTree
var subject_id := "surfer15"
const Appearance = preload("res://scripts/characters/character_appearance.gd")
var subjects: Array[Node3D] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		subject_id = args[0]
	assert(subject_id.is_valid_identifier())
	var scene := load("res://assets/characters/"+subject_id+".tscn") as PackedScene
	assert(scene != null)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("f0ebe1")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.62
	root.world_3d.environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38,-35,0)
	root.add_child(light)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.set_orthogonal(4.35,0.01,60)
	camera.position = Vector3(0,2,20)
	for i in 8:
		var model := scene.instantiate()
		root.add_child(model)
		subjects.append(model)
		model.position.x = (i-1.5)*2.36
		model.rotation_degrees.y = [0,-45,-90,180][i%4]
		model.get_node("AnimationPlayer").active = false
		var sk: Skeleton3D = model.get_node("Scene/Root/Skeleton3D")
		var skin: Skin = sk.get_node("Body").skin
		for j in skin.get_bind_count():
			sk.set_bone_global_pose(j,skin.get_bind_pose(j).affine_inverse())
		model.set_expression(0)
		model.blink.stop()
	await process_frame
	await capture("fit")
	var divider := MeshInstance3D.new()
	divider.mesh = QuadMesh.new()
	divider.scale = Vector3(9,2,1)
	divider.position = Vector3(0,2.18,1)
	var matte := StandardMaterial3D.new()
	matte.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	matte.albedo_color = env.background_color
	divider.material_override = matte
	root.add_child(divider)
	camera.size = 3.4
	camera.position.y = 3.18
	for i in 8:
		var model = subjects[i]
		model.position = Vector3((i%4-1.5)*1.82,0.86 if i<4 else -0.86,0 if i<4 else 2)
		model.rotation.y = 0
		model.set_expression(i,true)
		model.blink.stop()
		assert(model.pose.frame == model.appearance.expression_frame_for(i))
		assert(model.pose.material.get_shader_parameter("expression_frame") == i)
		assert(model.appearance == subjects[0].appearance)
		if i>0:
			assert(model.pose.material != subjects[0].pose.material)
	await capture("faces")
	var extra := [8,9,10,11,12,4,3,0]
	for i in 8:
		var actor = subjects[i]
		actor.set_expression(extra[i],true)
		actor.blink.stop()
		if i == 5:
			actor.face.blink()
			actor.blink.stop()
			assert(actor.face.blinking and actor.pose.mouth_shape == Appearance.Mouth.SMILE)
		if i>=6:
			actor.face.set_gaze(Vector2.LEFT if i==6 else Vector2.RIGHT)
	await capture("reactions")
	subjects[5].face.end_blink()
	var first = subjects[0]
	first.set_expression(0,true)
	subjects[1].set_expression(0,true)
	first.toggle_blink()
	assert(first.face.blinking and first.pose.frame == 0)
	first.toggle_blink()
	assert(first.pose.frame == 0)
	for shape in Appearance.Mouth.values():
		first.pose.set_mouth(shape)
		assert(first.pose.material.get_shader_parameter("mouth_frame") == shape)
		assert(subjects[1].pose.mouth_shape == 0)
	first.pose.clear_mouth()
	var face = first.face
	face.set_expression(Appearance.FaceExpression.HAPPY,true)
	face.blink()
	assert(face.blinking and face.pose.mouth_shape == Appearance.Mouth.SMILE)
	face.set_mouth(Appearance.Mouth.OPEN)
	face.react(Appearance.FaceExpression.IMPACT,0.1)
	assert(not face.blinking and face.pose.mouth_override == -1)
	face.set_expression(Appearance.FaceExpression.WORRIED)
	face.react(Appearance.FaceExpression.SCARED,0.1)
	assert(face.expression == Appearance.FaceExpression.IMPACT)
	await create_timer(0.17).timeout
	assert(face.expression == Appearance.FaceExpression.WORRIED)
	await create_timer(0.18).timeout
	assert(is_equal_approx(face.material.get_shader_parameter("face_blend"),1.0))
	face.react(Appearance.FaceExpression.DEFEAT,0.0)
	face.react(Appearance.FaceExpression.IMPACT,0.1)
	face.blink()
	assert(face.expression == Appearance.FaceExpression.DEFEAT and not face.blinking)
	face.reset()
	assert(face.expression == Appearance.FaceExpression.NEUTRAL)
	print("Independent expressions, blink and mouth overrides passed")
	print("TEST_RESULT: PASS")
	quit()

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png("res://tests/"+subject_id+"-"+label+".png")
	assert(error == OK)
