extends Node

const Appearance = preload("res://scripts/characters/character_appearance.gd")
const FacialPose = preload("res://scripts/characters/facial_pose.gd")

const FaceState = Appearance.FaceExpression
@export var appearance: Appearance = preload("res://assets/characters/appearances/indian_male.tres")
var actor: CharacterBody3D
var material: ShaderMaterial
var pose: FacialPose
var expression := FaceState.NEUTRAL
var resting_expression := FaceState.NEUTRAL
var automatic_blink := true
var blink_timer: Timer
var recovery_timer: Timer

func _ready() -> void:
	pose = FacialPose.new(appearance)
	material = pose.material
	for mesh in actor.visual.find_children("*", "MeshInstance3D", true, false):
		# Only the body skin, not future accessories attached to the skeleton.
		if mesh.mesh == null or mesh.mesh.get_surface_count() != 1:
			continue
		var original: Material = mesh.mesh.surface_get_material(0)
		if original != null and original.resource_name == "skin":
			mesh.material_override = material
	blink_timer = Timer.new()
	blink_timer.one_shot = true
	add_child(blink_timer)
	recovery_timer = Timer.new()
	recovery_timer.one_shot = true
	add_child(recovery_timer)
	blink_timer.timeout.connect(blink)
	recovery_timer.timeout.connect(recover)
	actor.hit_received.connect(on_hit)
	actor.focus_changed.connect(on_focus_changed)
	schedule_blink()

func set_expression(value: Appearance.FaceExpression) -> void:
	if value == expression:
		return
	if value == FaceState.IMPACT:
		clear_mouth()
	expression = value
	if value != FaceState.BLINK and value != FaceState.IMPACT:
		resting_expression = value
	pose.set_frame(appearance.expression_frame_for(value))

func set_mouth(shape: Appearance.Mouth) -> void:
	if actor.health > 0 and expression != FaceState.IMPACT:
		pose.set_mouth(shape)

func clear_mouth() -> void:
	pose.clear_mouth()

func schedule_blink() -> void:
	if automatic_blink and actor.health > 0:
		blink_timer.start(randf_range(2.5, 5.0))

func blink() -> void:
	if expression == FaceState.IMPACT or actor.health <= 0:
		return
	set_expression(FaceState.BLINK)
	recovery_timer.start(0.12)

func on_hit(_head_hit: bool) -> void:
	blink_timer.stop()
	set_expression(FaceState.IMPACT)
	if actor.health > 0:
		recovery_timer.start(0.35)
	else:
		recovery_timer.stop()

func recover() -> void:
	set_expression(resting_expression)
	schedule_blink()

var focused := false

func on_focus_changed(value: bool) -> void:
	focused = value
	resting_expression = FaceState.FOCUSED if focused else FaceState.NEUTRAL
	if actor.health > 0 and expression != FaceState.IMPACT and expression != FaceState.BLINK:
		set_expression(resting_expression)
