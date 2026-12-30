extends Node3D
## Share the same immutable clips as the current match characters.
const Model = preload("res://assets/reanimated-char/character-medium.glb")
const Clips = preload("res://scripts/character_animations.gd")
const Appearance = preload("res://scripts/characters/base15_appearance.gd")
@export var appearance: Appearance
const Pose = preload("res://scripts/characters/facial_pose.gd")
const Face = Appearance.FaceExpression
var external_animation := false
var pose: Pose
var expression: Face:
	get: return face.expression if face else Face.NEUTRAL
var blink: Timer
const Controller = preload("res://scripts/characters/face_controller.gd")
var face: Controller

func _ready() -> void:
	if appearance:
		var body: MeshInstance3D = $Scene/Root/Skeleton3D/Body
		appearance.dress(body)
		pose = Pose.new(appearance)
		pose.material.shader = preload("res://scripts/characters/base15_skin.gdshader")
		pose.material.set_shader_parameter("skin_gain",appearance.skin_gain)
		body.material_override = pose.material
		if appearance.limbs:
			pose.material.set_shader_parameter("limb_texture",appearance.limb_texture)
			$Scene/Root/Skeleton3D/Limbs.material_override = pose.material
		if not face:
			face = Controller.new()
		add_child(face)
		face.setup(pose)
		blink = face.blink_timer
	if external_animation:
		return
	if appearance:
		$AnimationPlayer.current_animation_changed.connect(on_clip)
	$AnimationPlayer.add_animation_library("",shared_clips())
	$AnimationPlayer.play("Idle")

static func shared_clips() -> AnimationLibrary:
	if not Clips.shared_library:
		var source := Model.instantiate()
		Clips.get_library(source.get_node("AnimationPlayer"),source.get_node("Scene/Root/Skeleton3D"))
		source.free()
	return Clips.shared_library


func set_expression(state: Face, instant := false) -> void:
	face.set_expression(state,instant)

func toggle_blink() -> void:
	if face.blinking:
		face.end_blink()
	else:
		face.blink()

func on_clip(clip: String) -> void:
	face.set_gaze(Vector2.LEFT if clip == "Dodge Left" else Vector2.RIGHT if clip == "Dodge Right" else Vector2.ZERO)
	if clip == "Idle" and face.priority in [80,100]:
		face.reset()
	match clip:
		"Celebration": face.react(Face.VICTORY,0.0)
		"Death 01": face.react(Face.DEFEAT,0.0)
		"Hit Head","Hit Chest": face.react(Face.IMPACT,0.35)
		"Roll","Overhand Throw": set_expression(Face.EFFORT)
		"Jump","Jump Start","Ninja Jump Start": set_expression(Face.SURPRISED)
		"Dodge Left","Dodge Right": set_expression(Face.SCARED)
		"Idle Tired": set_expression(Face.TIRED)
		"Idle": set_expression(Face.NEUTRAL)
		_: set_expression(Face.FOCUSED)

