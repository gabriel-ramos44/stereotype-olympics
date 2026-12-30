extends Node3D
@export var model_scene: PackedScene = preload("res://assets/characters/base15.scn")
const SAMPLES = ["Idle","Sprint","Crouch Idle","Jump","Overhand Throw","Dodge Left","Roll","Slide"]
const PHASES = [0.25,0.05,0.3,0.4,0.31,0.42,0.48,0.45]
var page := 0
var players: Array[AnimationPlayer] = []

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("293446")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.5
	get_viewport().world_3d.environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38,-35,0)
	add_child(light)
	var camera := Camera3D.new()
	add_child(camera)
	camera.set_orthogonal(10,0.01,60)
	camera.position = Vector3(0,0,20)
	var capture := OS.get_cmdline_user_args().has("--capture")
	for i in SAMPLES.size():
		var model := model_scene.instantiate() as Node3D
		add_child(model)
		model.position = Vector3((i%4-1.5)*4.32,0.4 if i<4 else -4.25,0)
		model.rotation_degrees.y = [-15,55,50,-45,55,0,-65,-40][i]
		var player: AnimationPlayer = model.get_node("AnimationPlayer")
		players.append(player)
		player.play(SAMPLES[i])
		player.advance(player.current_animation_length*PHASES[i])
		if capture:
			player.pause()
		else:
			player.animation_finished.connect(replay.bind(player),CONNECT_DEFERRED)
	if capture:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_tree().quit(get_viewport().get_texture().get_image().save_png("res://tests/"+model_scene.resource_path.get_file().get_basename()+"-motion.png"))

func replay(clip: StringName, player: AnimationPlayer) -> void:
	if player.assigned_animation == clip:
		player.play(clip)
		player.seek(0.0,true)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		for player in players:
			player.get_parent().rotate_y(event.relative.x*0.01)
	if event.is_action_pressed("ui_accept"):
		var clips := players[0].get_animation_list()
		page = (page+1) % (1+ceili(float(clips.size())/players.size()))
		for i in players.size():
			var label: String = SAMPLES[i] if page == 0 else clips[((page-1)*players.size()+i)%clips.size()]
			players[i].play(label)
			print(i+1," ",label)
