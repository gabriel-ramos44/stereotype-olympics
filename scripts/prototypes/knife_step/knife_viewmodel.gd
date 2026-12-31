extends Node3D
## Camera-space presentation: the machete held in the player's own skin tone.
const Shapes = preload("res://scripts/prototypes/knife_step/knife.gd")
var grip := Node3D.new()
const Arm = preload("res://scripts/prototypes/knife_step/viewmodel_arm.gd")
const Appearance = Arm.Appearance
const ELBOW := Vector3(0.49, -0.66, -0.08)
var appearance: Resource
var arm := Arm.new()
var cadence := 0.0
var contact_offset := Vector3.ZERO

func _ready() -> void:
	# Compress depth about the camera, preserving the projected hand size at close range.
	scale = Vector3.ONE * 0.105
	add_child(grip)
	var steel := Shapes.material(Color("aababc"))
	steel.metallic = 0.35
	var blade := MeshInstance3D.new()
	blade.mesh = Shapes.blade_mesh()
	blade.material_override = steel
	grip.add_child(blade)
	Shapes.box(grip, Vector3(0.046, 0.22, 0.045), Vector3.ZERO, Shapes.material(Color("603d2c")))
	Shapes.box(grip, Vector3(0.06, 0.025, 0.052), Vector3(0, 0.112, 0), steel)
	for mesh in find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.material_override.disable_receive_shadows = true
	grip.scale = Vector3.ONE * 0.74
	var look := appearance as Appearance
	# Players without a Base15 model yet borrow the turban character's skin.
	arm.look = look if look != null and look.limbs != null else preload("res://assets/characters/appearances/turban15.res")
	grip.add_child(arm)

func update_pose(delta: float, weight: float, attack: Vector3, wrist: Basis, stepping: float, moving: float, settle: float) -> void:
	cadence += delta * moving * 9
	var target := attack * Vector3(0.72, 0.95, 0.85) + Vector3(0, -0.035, -0.23)
	var rest := Vector3(0.32, -0.365 + sin(cadence) * 0.008 * moving - stepping * 0.07, -0.61)
	grip.position = rest.lerp(target, weight) + contact_offset * settle
	grip.basis = wrist * 0.74
	position = Vector3.ZERO
	rotation.z = 0
	align_arm()

func align_tip(point: Vector3, amount := 1.0) -> void:
	# Keep the hand in frame and put the tip on the camera ray through the hit.
	var camera := get_parent() as Camera3D
	var eye := camera.get_camera_transform()
	var ray := eye.affine_inverse() * point
	if amount >= 1.0:
		contact_offset = Vector3.ZERO
	if ray.z >= -camera.near or not get_viewport().get_visible_rect().has_point(camera.unproject_position(point)):
		return
	var tip := grip.transform * Shapes.BLADE_TIP
	var projected := ray * (tip.z / ray.z)
	var correction := projected - tip
	if amount >= 1.0:
		contact_offset = correction
	grip.position += correction * amount
	position = camera.to_local(eye.origin)
	align_arm()

func align_arm() -> void:
	arm.reach_elbow(grip.transform.affine_inverse() * ELBOW)
