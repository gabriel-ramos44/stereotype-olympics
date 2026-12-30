extends "res://scripts/characters/face_controller.gd"

@export var appearance: Appearance = preload("res://assets/characters/appearances/indian_male.tres")
var actor: CharacterBody3D
var focused := false
var effort_mouth := false

func _ready() -> void:
	actor.hit_received.connect(on_hit)
	actor.focus_changed.connect(on_focus_changed)
	# Modular visuals set up their own skin and supply the pose after attachment.
	const ModularLook = preload("res://scripts/characters/base15_appearance.gd")
	if appearance is ModularLook:
		return
	setup(FacialPose.new(appearance))
	for mesh in actor.visual.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh == null or mesh.mesh.get_surface_count()!=1:
			continue
		var original: Material = mesh.mesh.surface_get_material(0)
		if original != null and original.resource_name=="skin":
			mesh.material_override = material

func on_hit(_head_hit: bool) -> void:
	react(FaceState.IMPACT,0.35 if actor.health>0 else 0.0)

func on_focus_changed(value: bool) -> void:
	if effort_mouth:
		clear_mouth()
		effort_mouth = false
	focused = value
	set_expression(FaceState.FOCUSED if focused else FaceState.NEUTRAL)

func on_effort(level: int) -> void:
	if focused:
		set_expression([FaceState.FOCUSED,FaceState.EFFORT,FaceState.ANGRY][level])
		if level == 2 and pose.mouth_override == -1 and priority == 0:
			set_mouth(Appearance.Mouth.WIDE)
			effort_mouth = true
		elif level < 2 and effort_mouth:
			clear_mouth()
			effort_mouth = false

func on_result(won: bool) -> void:
	resting_expression = FaceState.VICTORY if won else FaceState.DEFEAT
	react(resting_expression,0.0)
