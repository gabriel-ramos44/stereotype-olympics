extends Skeleton3D
## First-person fist sculpted closed on the handle, tinted with the appearance's skin.
const Pose = preload("res://scripts/characters/facial_pose.gd")
const Appearance = preload("res://scripts/characters/base15_appearance.gd")
const FIST = preload("res://assets/characters/knife_hand.res")
var look: Appearance
var wrist: Vector3 = FIST.get_meta("wrist")
var neutral: Vector3 = FIST.get_meta("neutral")

func _ready() -> void:
	for label in ["Hand", "Wrist", "Forearm"]:
		var bone := add_bone(label)
		set_bone_rest(bone, Transform3D(Basis.IDENTITY, wrist))
		set_bone_pose_position(bone, wrist)
	var skin: ShaderMaterial = Pose.new(look).material
	skin.shader = preload("res://scripts/prototypes/knife_step/viewmodel_skin.gdshader")
	skin.set_shader_parameter("skin_gain", look.skin_gain)
	skin.set_shader_parameter("limb_texture", skin_ramp())
	var fist := MeshInstance3D.new()
	fist.name = "Fist"
	fist.mesh = FIST
	fist.material_override = skin
	fist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fist.extra_cull_margin = 100.0
	add_child(fist)
	fist.skeleton = NodePath("..")

func skin_tone() -> Color:
	var image := look.limb_texture.get_image()
	if image.is_compressed():
		image.decompress()
	var limit := Vector2(image.get_size() - Vector2i.ONE)
	var uvs: PackedVector2Array = look.limbs.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var mean := Color.BLACK
	for uv in uvs:
		mean += image.get_pixelv(Vector2i((uv * Vector2(image.get_size())).clamp(Vector2.ZERO, limit))) / uvs.size()
	return mean

func skin_ramp() -> ImageTexture:
	# The mesh UVs hold contact shade across and knuckle warmth down.
	var tone := skin_tone()
	var ramp := Image.create(32, 8, false, Image.FORMAT_RGB8)
	for x in 32:
		for y in 8:
			var warm := tone.lerp(tone * Color(1.0, 0.80, 0.74), y / 7.0 * 0.6)
			ramp.set_pixel(x, y, (warm * Color(0.50, 0.36, 0.33)).lerp(warm, x / 31.0))
	return ImageTexture.create_from_image(ramp)

func reach_elbow(elbow: Vector3) -> void:
	var bend := Quaternion(neutral, (elbow - wrist).normalized())
	set_bone_pose_rotation(1, Quaternion.IDENTITY.slerp(bend, 0.5))
	set_bone_pose_rotation(2, bend)
