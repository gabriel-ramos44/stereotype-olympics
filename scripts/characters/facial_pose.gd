extends RefCounted
## Shared material setup for both minigames; mutable expression state stays per actor.

const Appearance = preload("res://scripts/characters/character_appearance.gd")
const SHADER = preload("res://scripts/characters/facial_expression.gdshader")
var appearance: Appearance
var material: ShaderMaterial
var frame := -1
var mouth_override := -1
var mouth_shape := Appearance.Mouth.CLOSED

func _init(value: Appearance) -> void:
	appearance = value
	assert(appearance != null and appearance.skin_texture != null and appearance.clean_face_texture != null and appearance.expression_atlas != null)
	assert(appearance.atlas_columns > 0)
	for state in Appearance.FaceExpression.values():
		var expression_frame := appearance.expression_frame_for(state)
		assert(expression_frame >= 0 and expression_frame < appearance.atlas_columns, "Expression frame is outside the atlas")
	if appearance.mouth_atlas != null:
		assert(appearance.mouth_columns > 0 and appearance.mouth_frames.size() in [6,Appearance.Mouth.size()])
		assert(appearance.default_mouth_shapes.size() == appearance.atlas_columns)
		for mouth_frame in appearance.mouth_frames:
			assert(mouth_frame >= 0 and mouth_frame < appearance.mouth_columns)
		for shape in appearance.default_mouth_shapes:
			assert(shape >= 0 and shape < Appearance.Mouth.size())
	material = ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("skin_texture", appearance.skin_texture)
	material.set_shader_parameter("use_clothing", appearance.clothing_texture != null)
	if appearance.clothing_texture != null:
		material.set_shader_parameter("clothing_texture", appearance.clothing_texture)
	material.set_shader_parameter("clean_face_texture", appearance.clean_face_texture)
	material.set_shader_parameter("expression_atlas", appearance.expression_atlas)
	material.set_shader_parameter("atlas_columns", float(appearance.atlas_columns))
	material.set_shader_parameter("use_mouth_atlas", appearance.mouth_atlas != null)
	if appearance.mouth_atlas != null:
		material.set_shader_parameter("mouth_atlas", appearance.mouth_atlas)
		material.set_shader_parameter("mouth_columns", float(appearance.mouth_columns))
	var region := appearance.face_region
	material.set_shader_parameter("face_rect", Vector4(region.position.x, region.position.y, region.size.x, region.size.y))
	set_frame(appearance.neutral_frame)

func set_frame(value: int) -> void:
	assert(value >= 0 and value < appearance.atlas_columns)
	if value == frame:
		return
	frame = value
	material.set_shader_parameter("expression_frame", frame)
	update_mouth()

func set_mouth(shape: Appearance.Mouth) -> void:
	assert(shape >= 0 and shape < Appearance.Mouth.size())
	if mouth_override != shape:
		mouth_override = shape
		update_mouth()

func clear_mouth() -> void:
	if mouth_override != -1:
		mouth_override = -1
		update_mouth()

func update_mouth() -> void:
	mouth_shape = mouth_override if mouth_override >= 0 else appearance.default_mouth_for(frame)
	if appearance.mouth_atlas != null:
		var mapped := mouth_shape if mouth_shape < appearance.mouth_frames.size() else Appearance.Mouth.TEETH
		material.set_shader_parameter("mouth_frame", appearance.mouth_frames[mapped])
