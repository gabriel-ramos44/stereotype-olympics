extends Node3D
## Decorative marine wildlife follows an open-water oval.
@export var center := Vector3.ZERO
@export var radius := Vector2(12,22)
@export var speed := 2.0
@export var phase := 0.0
@export var model_yaw := 0.0
@export var body_sway := .035
@export var body_roll := .025
@export var model_scene: PackedScene
@export var model_scale := 1.0
var elapsed := 0.0

func _ready() -> void:
	if model_scene != null:
		var visual := model_scene.instantiate() as Node3D
		visual.scale = Vector3.ONE*model_scale
		add_child(visual)
	for player: AnimationPlayer in find_children("*","AnimationPlayer",true,false):
		for animation in player.get_animation_list():
			if animation != "RESET":
				var clip := player.get_animation(animation)
				clip.loop_mode = Animation.LOOP_LINEAR
				player.play(animation)
				break
	update_pose()

func _process(delta: float) -> void:
	elapsed += delta
	update_pose()

func update_pose() -> void:
	var angle := phase+elapsed*speed/maxf(radius.x,radius.y)
	position = center+Vector3(cos(angle)*radius.x,sin(elapsed*1.6+phase)*.07,sin(angle)*radius.y)
	var forward := Vector3(-sin(angle)*radius.x,0,cos(angle)*radius.y)
	rotation.y = atan2(-forward.x,-forward.z)
	var model := get_child(0) as Node3D
	model.rotation.y = model_yaw+sin(elapsed*3.0)*body_sway
	model.rotation.z = sin(elapsed*2.3+phase)*body_roll
