extends Node3D
## Presentation only. The original model, skeleton and UVs stay intact.

const MODEL = preload("res://assets/reanimated-char/character-medium.glb")
const DEFAULT_APPEARANCE = preload("res://assets/characters/appearances/japanese_male.tres")
const FacialPose = preload("res://scripts/characters/facial_pose.gd")
const Appearance = preload("res://scripts/characters/character_appearance.gd")
const AnimationSet = preload("res://scripts/minigames/japan_subway/subway_animation_library.gd")
const PhoneAnimation = preload("res://scripts/minigames/japan_subway/subway_phone_animation.gd")
const SEATED_VARIANTS = AnimationSet.SEATED_VARIANTS

static var phone_mesh: BoxMesh
static var phone_material: StandardMaterial3D
static var screen_mesh: BoxMesh
static var screen_material: StandardMaterial3D
static var lens_mesh: SphereMesh
static var lens_material: StandardMaterial3D

@export var appearance: Appearance = DEFAULT_APPEARANCE
@export_range(-1, 9) var seated_variant := -1
var visual: Node3D
var animator: AnimationPlayer
var skeleton: Skeleton3D
var face_material: ShaderMaterial
var face_pose: FacialPose
var phone: BoneAttachment3D
var phone_body: MeshInstance3D
var active_clip := ""
var photo_flash: Node3D

func flash_photo() -> void:
	if photo_flash == null:
		photo_flash = preload("res://scripts/minigames/japan_subway/subway_photo_flash.gd").new()
		add_child(photo_flash)
	photo_flash.fire(phone_body.to_global(Vector3(-0.045, 0.09, 0.025) / 0.48))
var reaction_left := 0.0
var focused := false
var celebrating := false
var fainted := false
var phone_aim_yaw := 0.0
var aim_weight := 0.0
var spine_bone := -1
var head_bone := -1

func _ready() -> void:
	visual = MODEL.instantiate()
	visual.scale = Vector3.ONE * 0.48
	add_child(visual)
	animator = visual.find_child("AnimationPlayer", true, false)
	skeleton = visual.find_child("Skeleton3D", true, false)
	var library := AnimationSet.get_library(animator, skeleton)
	for key in animator.get_animation_library_list():
		animator.remove_animation_library(key)
	animator.add_animation_library("", library)
	spine_bone = skeleton.find_bone("Spine")
	head_bone = skeleton.find_bone("Head")
	animator.mixer_applied.connect(apply_phone_aim)
	animator.animation_finished.connect(finish_phone_transition)
	apply_appearance()
	if appearance.head_accessory:
		var mount := BoneAttachment3D.new()
		mount.bone_name = "Head"
		skeleton.add_child(mount)
		mount.add_child(appearance.head_accessory.instantiate())
	build_phone()
	play(posture_clip("Idle", "Idle"))
	if seated_variant >= 0:
		align_seated_pose()

func align_seated_pose() -> void:
	# Re-align only when selecting a pose, never every frame or during an action.
	visual.position = Vector3.ZERO
	animator.play(posture_clip("Idle", "Idle"), 0.0)
	animator.advance(0.0)
	var pelvis := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin)
	visual.position = Vector3(0, 0.37, 0) - to_local(pelvis)

func select_seated_variant(value: int) -> void:
	var next := clampi(value, 0, SEATED_VARIANTS.size() - 1)
	var changed := seated_variant != next
	seated_variant = next
	reset_pose()
	if changed:
		align_seated_pose()

func posture_clip(state: String, standing_clip: String) -> String:
	return "Seat%d%s" % [seated_variant, state] if seated_variant >= 0 else standing_clip

func apply_appearance() -> void:
	face_pose = FacialPose.new(appearance)
	face_material = face_pose.material
	for mesh in visual.find_children("*", "MeshInstance3D", true, false):
		if mesh.mesh == null or mesh.mesh.get_surface_count() != 1:
			continue
		var original: Material = mesh.mesh.surface_get_material(0)
		if original != null and original.resource_name == "skin":
			mesh.material_override = face_material
	set_face(appearance.neutral_frame)

func build_phone() -> void:
	if phone_mesh == null:
		phone_mesh = BoxMesh.new()
		phone_mesh.size = Vector3(0.145, 0.25, 0.018) / 0.48
		phone_material = StandardMaterial3D.new()
		phone_material.albedo_color = Color("233848")
		phone_material.roughness = 0.4
		screen_mesh = BoxMesh.new()
		screen_mesh.size = Vector3(0.125, 0.215, 0.003) / 0.48
		screen_material = StandardMaterial3D.new()
		screen_material.albedo_color = Color("79dce5")
		screen_material.emission_enabled = true
		screen_material.emission = Color("318f9c")
		lens_mesh = SphereMesh.new()
		lens_mesh.radius = 0.012 / 0.48
		lens_mesh.height = 0.024 / 0.48
		lens_mesh.radial_segments = 12
		lens_mesh.rings = 6
		lens_material = StandardMaterial3D.new()
		lens_material.albedo_color = Color("0c1e2e")
	phone = BoneAttachment3D.new()
	phone.bone_name = "RightHand"
	skeleton.add_child(phone)
	phone_body = MeshInstance3D.new()
	phone_body.mesh = phone_mesh
	phone_body.material_override = phone_material
	phone_body.transform = Transform3D(Basis(Vector3.UP, PI), PhoneAnimation.MOUNT_OFFSET)
	phone.add_child(phone_body)
	var screen := MeshInstance3D.new()
	screen.mesh = screen_mesh
	screen.material_override = screen_material
	screen.position = Vector3(0, 0, -0.0105) / 0.48
	phone_body.add_child(screen)
	var lens := MeshInstance3D.new()
	lens.mesh = lens_mesh
	lens.material_override = lens_material
	lens.position = Vector3(-0.045, 0.09, 0.009) / 0.48
	phone_body.add_child(lens)
	phone.hide()

func play(clip: String) -> void:
	if active_clip != clip:
		active_clip = clip
		animator.play(clip, 0.14)

func apply_phone_aim() -> void:
	if aim_weight <= 0.0 or spine_bone < 0:
		return
	var basis := skeleton.get_bone_global_pose(spine_bone).basis
	PhoneAnimation.set_global_basis(skeleton, spine_bone, Basis(Vector3.UP, phone_aim_yaw * aim_weight) * basis)

func finish_phone_transition(clip: StringName) -> void:
	if reaction_left > 0.0 or celebrating or fainted:
		return
	if clip == posture_clip("Raise", "PhoneRaise") and focused:
		play(posture_clip("Capture", "PhoneHold"))
	elif clip == posture_clip("Lower", "PhoneLower") and not focused:
		phone.hide()
		play(posture_clip("Idle", "Idle"))

func reset_pose() -> void:
	fainted = false
	focused = false
	celebrating = false
	reaction_left = 0.0
	aim_weight = 0.0
	phone.hide()
	clear_mouth()
	set_face(appearance.neutral_frame)
	play(posture_clip("Idle", "Idle"))

func set_face(frame: int) -> void:
	face_pose.set_frame(frame)

func set_expression(value: Appearance.FaceExpression) -> void:
	set_face(appearance.expression_frame_for(value))

func set_mouth(shape: Appearance.Mouth) -> void:
	if not fainted and reaction_left <= 0.0:
		face_pose.set_mouth(shape)

func clear_mouth() -> void:
	face_pose.clear_mouth()

func face_position() -> Vector3:
	var head := skeleton.get_bone_global_pose(head_bone)
	return skeleton.to_global(head * (Vector3(0, 0.10, 0.12) / 0.48))

func set_phone_state(raised: bool) -> void:
	if fainted:
		return
	var changed := raised != focused
	focused = raised
	if reaction_left > 0.0 or celebrating:
		if not raised:
			phone.hide()
		return
	if raised:
		phone.show()
		if changed:
			play(posture_clip("Raise", "PhoneRaise"))
		elif active_clip != posture_clip("Raise", "PhoneRaise"):
			play(posture_clip("Capture", "PhoneHold"))
	elif changed:
		play(posture_clip("Lower", "PhoneLower"))
		# The standing passenger's screen disappears as soon as the safe phase ends.
		if seated_variant < 0:
			phone.hide()
	elif active_clip != posture_clip("Lower", "PhoneLower"):
		phone.hide()
		play(posture_clip("Idle", "Idle"))
	set_face(appearance.focused_frame if raised else appearance.neutral_frame)

func react() -> void:
	if fainted:
		return
	clear_mouth()
	reaction_left = 0.65
	phone.hide()
	play(posture_clip("React", "Hit Head"))
	set_face(appearance.impact_frame)

func faint() -> void:
	if fainted or seated_variant < 0:
		return
	fainted = true
	clear_mouth()
	focused = false
	celebrating = false
	reaction_left = 0.0
	aim_weight = 0.0
	phone.hide()
	# The existing impact atlas frame is also the persistent defeated face in India.
	set_face(appearance.impact_frame)
	active_clip = posture_clip("Faint", "Idle")
	animator.play(active_clip, 0.35)

func celebrate() -> void:
	if fainted:
		return
	celebrating = true
	phone.hide()
	play(posture_clip("Celebrate", "Celebration"))

func _process(delta: float) -> void:
	var aim_target := 1.0 if focused and seated_variant >= 0 and reaction_left <= 0.0 and not celebrating else 0.0
	aim_weight = move_toward(aim_weight, aim_target, delta / 0.22)
	if reaction_left > 0.0:
		reaction_left = maxf(0.0, reaction_left - delta)
		if reaction_left == 0.0:
			set_phone_state(focused)
