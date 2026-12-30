extends "res://scripts/minigames/japan_subway/subway_character.gd"
## Independently varies reading poses; never changes a safe window or a catch.

const Reading = preload("res://scripts/minigames/japan_subway/subway_passenger_animation.gd")
const Turns = preload("res://scripts/minigames/japan_subway/subway_passenger_turn.gd")
var reading_profile := -1
var reading_left := 0.0
var attention_warning := false
var pose_rng := RandomNumberGenerator.new()
var pose_bag: Array[int] = []
var watch_idle_index := -1
var turn_active := false
var turn_clip := ""
var turn_from := 0.0
var turn_angle := 0.0
var turn_target := 0.0
var turn_elapsed := 0.0
var turn_duration := 0.85
var turn_lower_only := false
var pepper_active := false
var pepper_mount: Node3D
var pepper_nozzle: Marker3D
static var pepper_body_mesh: CylinderMesh
static var pepper_band_mesh: CylinderMesh
static var pepper_cap_mesh: BoxMesh
static var pepper_materials: Array[StandardMaterial3D] = []

func _ready() -> void:
	pose_rng.seed = 9017
	super._ready()
	animator.mixer_applied.connect(apply_turn_overlay)
	build_pepper_can()

func build_pepper_can() -> void:
	if pepper_body_mesh == null:
		pepper_body_mesh = CylinderMesh.new()
		pepper_body_mesh.height = 0.17 / 0.48
		pepper_body_mesh.top_radius = 0.032 / 0.48
		pepper_body_mesh.bottom_radius = 0.032 / 0.48
		pepper_body_mesh.radial_segments = 12
		pepper_band_mesh = CylinderMesh.new()
		pepper_band_mesh.height = 0.05 / 0.48
		pepper_band_mesh.top_radius = 0.033 / 0.48
		pepper_band_mesh.bottom_radius = 0.033 / 0.48
		pepper_band_mesh.radial_segments = 12
		pepper_cap_mesh = BoxMesh.new()
		pepper_cap_mesh.size = Vector3(0.045, 0.025, 0.045) / 0.48
		for color in ["d84628", "f6cf65", "253947"]:
			var material := StandardMaterial3D.new()
			material.albedo_color = Color(color)
			material.roughness = 0.5
			pepper_materials.append(material)
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = "RightHand"
	skeleton.add_child(attachment)
	pepper_mount = Node3D.new()
	pepper_mount.position = Vector3(0, 0.03, 0) / 0.48
	attachment.add_child(pepper_mount)
	var meshes: Array[Mesh] = [pepper_body_mesh, pepper_band_mesh, pepper_cap_mesh]
	for index in range(3):
		var item := MeshInstance3D.new()
		item.mesh = meshes[index]
		item.material_override = pepper_materials[index]
		item.position = Vector3(0, [0.075, 0.085, 0.17][index], 0) / 0.48
		pepper_mount.add_child(item)
	pepper_nozzle = Marker3D.new()
	pepper_nozzle.position = Vector3(0, 0.17, 0.033) / 0.48
	pepper_mount.add_child(pepper_nozzle)
	pepper_mount.hide()

func begin_pepper_spray(face: Vector3, aim_time: float) -> void:
	pepper_active = true
	turn_active = false
	set_phone_state(false)
	phone.hide()
	pepper_mount.hide()
	var direction := face - global_position
	var heading: float = atan2(direction.x, direction.z) - get_parent().global_rotation.y
	start_turn(heading, aim_time, false)

func hold_pepper_spray() -> void:
	finish_turn()
	play("PassengerPepper")
	pepper_mount.show()

func aim_pepper_nozzle(face: Vector3) -> void:
	if pepper_mount.global_position.distance_squared_to(face) > 0.0001:
		pepper_mount.look_at(face, Vector3.UP, true)

func end_pepper_spray() -> void:
	pepper_active = false
	turn_active = false
	if pepper_mount != null:
		pepper_mount.hide()

func posture_clip(state: String, standing_clip: String) -> String:
	if reading_profile >= 0 and state in ["Raise", "Capture", "Lower", "Cue"]:
		return "Passenger%d%s" % [reading_profile, state]
	return super.posture_clip(state, standing_clip)

func select_reading_profile(index: int) -> void:
	reading_profile = clampi(index, 0, Reading.PROFILES.size() - 1)
	if focused and reaction_left <= 0.0 and not celebrating:
		play(posture_clip("Capture", "PhoneHold"))

func choose_reading_profile() -> void:
	if pose_bag.is_empty():
		for index in range(Reading.PROFILES.size()):
			pose_bag.append(index)
		for index in range(pose_bag.size() - 1, 0, -1):
			var other := pose_rng.randi_range(0, index)
			var saved := pose_bag[index]
			pose_bag[index] = pose_bag[other]
			pose_bag[other] = saved
		if pose_bag.back() == reading_profile:
			var saved := pose_bag[0]
			pose_bag[0] = pose_bag.back()
			pose_bag[pose_bag.size() - 1] = saved
	select_reading_profile(pose_bag.pop_back())
	reading_left = pose_rng.randf_range(1.2, 1.8)

func show_reading_face() -> void:
	# The legacy passenger uses the impact cell for reading. Base15 reserves it for X eyes.
	const ModularLook = preload("res://scripts/characters/base15_appearance.gd")
	set_face(appearance.neutral_frame if appearance is ModularLook else appearance.impact_frame)

func begin_reading(return_duration := 0.85) -> void:
	if pepper_active:
		return
	turn_active = false
	attention_warning = false
	choose_reading_profile()
	set_phone_state(true)
	# Returning to the forward reading position also steps, while keeping the grip.
	start_turn(0.0, return_duration, true)

func begin_scan_turn(target_yaw: float, duration: float) -> void:
	if pepper_active:
		return
	turn_active = false
	set_phone_state(false)
	phone.hide()
	start_turn(target_yaw, duration, false)

func start_turn(target_yaw: float, duration: float, lower_only: bool) -> void:
	turn_from = rotation.y
	turn_angle = wrapf(target_yaw - turn_from, -PI, PI)
	turn_target = turn_from + turn_angle
	turn_elapsed = 0.0
	turn_duration = maxf(0.01, duration)
	turn_lower_only = lower_only
	if absf(turn_angle) < 0.02:
		rotation.y = turn_target
		turn_active = false
		return
	turn_clip = Turns.choose_clip(turn_angle)
	turn_active = true
	if not lower_only:
		play(turn_clip)
		animator.speed_scale = animator.get_animation(turn_clip).length / turn_duration

func advance_turn(delta: float) -> void:
	if not turn_active:
		return
	turn_elapsed = minf(turn_duration, turn_elapsed + delta)
	rotation.y = turn_from + turn_angle * Turns.progress(turn_clip, turn_elapsed / turn_duration)
	if turn_elapsed >= turn_duration:
		finish_turn()

func finish_turn() -> void:
	if not turn_active:
		return
	rotation.y = turn_target
	turn_active = false
	if not focused:
		choose_watch_idle()

func choose_watch_idle() -> void:
	if pepper_active:
		return
	var next := pose_rng.randi_range(0, Reading.WATCH_IDLES.size() - 1)
	if watch_idle_index >= 0:
		next = pose_rng.randi_range(0, Reading.WATCH_IDLES.size() - 2)
		if next >= watch_idle_index:
			next += 1
	watch_idle_index = next
	play("PassengerWatch%d" % watch_idle_index)

func show_watch_pose() -> void:
	if pepper_active:
		return
	if focused:
		set_phone_state(false)
	phone.hide()
	finish_turn()
	if not active_clip.begins_with("PassengerWatch"):
		choose_watch_idle()

func apply_turn_overlay() -> void:
	if turn_active and turn_lower_only:
		Turns.apply_lower(skeleton, animator.get_animation(turn_clip), turn_clip, turn_elapsed / turn_duration)

func play(clip: String) -> void:
	if clip != active_clip:
		animator.speed_scale = 1.0
	super.play(clip)

func warn_before_scan(available_duration: float) -> void:
	if pepper_active:
		return
	attention_warning = true
	if focused:
		set_face(appearance.neutral_frame)
		play(posture_clip("Cue", "PhoneHold"))
		animator.speed_scale = animator.get_animation(active_clip).length / maxf(0.001, available_duration)

func _process(delta: float) -> void:
	super._process(delta)
	advance_turn(delta)
	if focused and not attention_warning and reaction_left <= 0.0 and not celebrating:
		reading_left -= delta
		if reading_left <= 0.0:
			choose_reading_profile()
