extends Node3D
const Actor = preload("res://scripts/actor.gd")
const STYLE = preload("res://assets/characters/surfer_study.res")

var subjects: Array[Actor] = []

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		for subject in subjects:
			subject.visual.rotate_y(event.relative.x*0.01)

func _ready() -> void:
	var root := get_viewport()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("efefef")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.72
	root.world_3d.environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35,-25,0)
	add_child(light)
	var camera := Camera3D.new()
	add_child(camera)
	camera.set_orthogonal(2.29,0.01,100)
	camera.position = Vector3(0,0.95,6)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 4.07
	root.msaa_3d = Viewport.MSAA_4X

	for i in 4:
		var actor := Actor.new()
		actor.appearance = STYLE
		add_child(actor)
		subjects.append(actor)
		actor.set_physics_process(false)
		actor.position.x = (i-1.5)*1.02
		actor.face.automatic_blink = false
		actor.face.blink_timer.stop()
		actor.animator.active = false
		var sk := actor.skeleton
		sk.reset_bone_poses()
		for side in ["Left","Right"]:
			var b := sk.find_bone(side+"Arm")
			var t := sk.get_bone_global_pose(b)
			var dir := sk.get_bone_global_pose(sk.find_bone(side+"Hand")).origin-t.origin
			t.basis = Basis(Quaternion(dir.normalized(), Vector3(sign(dir.x)*0.44,-1,0).normalized()))*t.basis
			sk.set_bone_global_pose(b,t)
		actor.visual.rotation_degrees.y = [0,-45,-90,180][i]
	if not OS.get_cmdline_user_args().has("--capture"):
		return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var err := root.get_texture().get_image().save_png("res://docs/visual/australian-study.png")
	for i in 4:
		var actor := subjects[i]
		actor.visual.rotation_degrees.y = [0,-30,30,0][i]
		actor.face.set_expression([0,4,3,2][i])
		actor.animator.active = true
		actor.animator.play("Idle")
		actor.animator.advance(0.3)
		actor.animator.active = false
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_tree().quit(err | root.get_texture().get_image().save_png("res://tests/surfer-study.png"))
