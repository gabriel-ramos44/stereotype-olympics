extends Node

const Appearance = preload("res://scripts/characters/character_appearance.gd")

enum FaceState { NEUTRAL, BLINK, IMPACT, FOCUSED }
const FACE_SHADER = preload("res://scripts/characters/facial_expression.gdshader")
@export var appearance: Appearance = preload("res://assets/characters/appearances/indian_male.tres")
var actor: CharacterBody3D
var material: ShaderMaterial
var expression := FaceState.NEUTRAL
var automatic_blink := true
var blink_timer: Timer
var recovery_timer: Timer

func _ready() -> void:
	assert(appearance != null and appearance.skin_texture != null and appearance.clean_face_texture != null and appearance.expression_atlas != null, "Appearance requires skin, clean face and expression atlas textures")
	assert(appearance.atlas_columns > 0)
	for frame in [appearance.neutral_frame, appearance.blink_frame, appearance.impact_frame, appearance.focused_frame]:
		assert(frame >= 0 and frame < appearance.atlas_columns, "Expression frame is outside the atlas")
	material = ShaderMaterial.new()
	material.shader = FACE_SHADER
	material.set_shader_parameter("skin_texture", appearance.skin_texture)
	material.set_shader_parameter("expression_atlas", appearance.expression_atlas)
	material.set_shader_parameter("clean_face_texture", appearance.clean_face_texture)
	material.set_shader_parameter("atlas_columns", float(appearance.atlas_columns))
	var region: Rect2 = appearance.face_region
	material.set_shader_parameter("face_rect", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))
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
	material.set_shader_parameter("expression_frame", appearance.neutral_frame)
	schedule_blink()

func set_expression(value: FaceState) -> void:
	if value == expression:
		return
	expression = value
	var frames := [appearance.neutral_frame, appearance.blink_frame, appearance.impact_frame, appearance.focused_frame]
	material.set_shader_parameter("expression_frame", frames[int(value)])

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
	set_expression(FaceState.FOCUSED if focused else FaceState.NEUTRAL)
	schedule_blink()

var focused := false

func on_focus_changed(value: bool) -> void:
	focused = value
	if actor.health > 0 and expression != FaceState.IMPACT and expression != FaceState.BLINK:
		set_expression(FaceState.FOCUSED if focused else FaceState.NEUTRAL)
