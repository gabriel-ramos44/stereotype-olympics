extends Control
## Screen-space whole-body framing; rules and timing remain in the participant.

var player: Node3D
var subject: Node3D
var camera: Camera3D
var focus_bounds := Rect2()
var points := PackedVector2Array()
var units := PackedVector2Array()
var was_in_focus := false
var glow_left := 0.0
var feedback_left := 0.0
var feedback_success := false
var last_ratio := 1.60
var feedback_ratio := 1.0
var network_preview := false
var preview_held := false
var preview_progress := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index in range(128):
		units.append(Vector2.from_angle(TAU * index / 128.0))
	points.resize(13)
	hide()

func attach(actor: Node3D, target: Node3D, view: Camera3D) -> void:
	player = actor
	subject = target
	camera = view

func preview_capture(held: bool, elapsed: float) -> void:
	network_preview = true
	preview_held = held
	preview_progress = elapsed

func capture_raised() -> bool:
	return preview_held and not player.eliminated if network_preview else player.raised

func focus_amount() -> float:
	if network_preview:
		var fraction: float = preview_progress / player.capture_time
		return fraction * fraction
	return player.focus_amount()

func focus_aligned() -> bool:
	return capture_raised() and absf(focus_amount() - 1.0) <= player.FOCUS_TOLERANCE + 0.00001

func _process(delta: float) -> void:
	feedback_left = maxf(0.0, feedback_left - delta)
	visible = player != null and (capture_raised() or feedback_left > 0.0) and not player.stopped and not camera.is_position_behind(subject.global_position)
	modulate.a = minf(1.0, feedback_left / 0.15) if feedback_left > 0.0 and not capture_raised() else 1.0
	if not visible:
		was_in_focus = false
		glow_left = 0.0
		return
	var aligned := focus_aligned()
	if aligned and not was_in_focus:
		glow_left = 0.12
	else:
		glow_left = maxf(0.0, glow_left - delta)
	was_in_focus = aligned
	if capture_raised():
		last_ratio = 1.60 - 0.60 * focus_amount()
	var top := camera.unproject_position(subject.face_position() + Vector3.UP * 0.22)
	var bottom := camera.unproject_position(subject.global_position - Vector3.UP * 0.03)
	var height := maxf(48.0, absf(bottom.y - top.y))
	var center := (top + bottom) * 0.5
	var radii := Vector2(height * 0.44, height * 0.60)
	focus_bounds = Rect2(center - radii, radii * 2.0)
	queue_redraw()

func show_feedback(success: bool, duration: float) -> void:
	feedback_success = success
	feedback_ratio = last_ratio
	feedback_left = duration
	_process(0.0)

func clear_feedback() -> void:
	feedback_left = 0.0
	last_ratio = 1.60
	glow_left = 0.0
	modulate.a = 1.0
	hide()

func focus_marks(ratio: float, color: Color, width: float, offset := Vector2.ZERO) -> void:
	var radius := focus_bounds.size * 0.5 * ratio
	for corner in range(4):
		for index in range(points.size()):
			points[index] = focus_bounds.get_center() + offset + units[10 + corner * 32 + index] * radius
		draw_polyline(points, color, width, true)

func _draw() -> void:
	if player == null:
		return
	var aligned := focus_aligned()
	var shadow := Color(0.04, 0.12, 0.18, 0.65)
	var fixed_color := Color("35c6bb")
	var moving_color := Color("fff5e6")
	if aligned:
		fixed_color = Color("75dba2")
		moving_color = Color("bcffd3")
		focus_marks(1.0, Color(0.45, 1.0, 0.65, 0.20 * glow_left / 0.12), 9.0)
	if feedback_left > 0.0:
		fixed_color = Color("75dba2") if feedback_success else Color("f27d7a")
		moving_color = Color("bcffd3") if feedback_success else Color("ffb2a8")
		var glow := fixed_color
		glow.a = 0.16
		focus_marks(1.0, glow, 9.0)
	focus_marks(1.0, shadow, 5.0, Vector2(0, 1))
	focus_marks(1.0, fixed_color, 2.5)
	var ratio := feedback_ratio if feedback_left > 0.0 else last_ratio
	focus_marks(ratio, shadow, 5.0, Vector2(0, 1))
	focus_marks(ratio, moving_color, 2.5)
