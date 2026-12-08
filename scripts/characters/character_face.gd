extends Node

enum FaceState { NEUTRAL, BLINK, IMPACT }
const FACE_SHADER = preload("res://scripts/characters/facial_expression.gdshader")
const ATLAS = preload("res://assets/characters/faces/expressions.svg")
const SKIN = preload("res://assets/kenney_animated-characters-protagonists/Skins/indian-male-1.png")
@export var skin_texture: Texture2D = SKIN
@export var expression_atlas: Texture2D = ATLAS
@export var face_region := Rect2(271, 205, 100, 32)
var actor: CharacterBody3D
var material: ShaderMaterial
var expression := FaceState.NEUTRAL
var automatic_blink := true
var blink_timer: Timer
var recovery_timer: Timer

func _ready() -> void:
	material = ShaderMaterial.new()
	material.shader = FACE_SHADER
	material.set_shader_parameter("skin_texture", skin_texture)
	material.set_shader_parameter("expression_atlas", expression_atlas)
	material.set_shader_parameter("face_rect", Vector4(face_region.position.x, face_region.position.y, face_region.size.x, face_region.size.y))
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
	schedule_blink()

func set_expression(value: FaceState) -> void:
	if value == expression:
		return
	expression = value
	material.set_shader_parameter("expression_frame", int(value))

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
	set_expression(FaceState.NEUTRAL)
	schedule_blink()
