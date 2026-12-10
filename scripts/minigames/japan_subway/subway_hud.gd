extends CanvasLayer
## Event-driven local feedback. Capture progress is contextual; no opponent HUD.

const Sports = preload("res://scripts/ui/sports_theme.gd")
const FocusRing = preload("res://scripts/minigames/japan_subway/subway_focus_ring.gd")
const SHUTTER_SOUND = preload("res://assets/standalone-sounds/camera_shutter.mp3")
const ERROR_SOUND = preload("res://assets/standalone-sounds/error.mp3")
signal ready_pressed
signal replay_pressed
var root: Control
var intro: PanelContainer
var result: PanelContainer
var result_title: Label
var result_detail: Label
var capture_panel: PanelContainer
var capture_label: Label
var focus_ring: FocusRing
var feedback_audio: AudioStreamPlayer
var replay_button: Button
var ready_button: Button
var instructions: Label
var clock_panel: PanelContainer
var clock_label: Label

func _ready() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Sports.make_theme()
	add_child(root)
	feedback_audio = AudioStreamPlayer.new()
	feedback_audio.name = "PhotoFeedbackAudio"
	feedback_audio.volume_db = -6.0
	add_child(feedback_audio)
	focus_ring = FocusRing.new()
	root.add_child(focus_ring)
	focus_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro = centered_panel(Vector2(480, 310))
	var intro_box := VBoxContainer.new()
	intro_box.add_theme_constant_override("separation", 14)
	intro.add_child(intro_box)
	intro_box.add_child(label(tr("Candid Commute"), 28))
	instructions = label("", 16)
	intro_box.add_child(instructions)
	ready_button = Button.new()
	ready_button.text = tr("Ready")
	ready_button.pressed.connect(func():
		intro.hide()
		ready_pressed.emit())
	intro_box.add_child(ready_button)
	result = centered_panel(Vector2(400, 246))
	var result_box := VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 18)
	result.add_child(result_box)
	result_title = label("", 28)
	result_detail = label("", 17)
	result_box.add_child(result_title)
	result_box.add_child(result_detail)
	replay_button = Button.new()
	replay_button.text = tr("Play again")
	replay_button.pressed.connect(func(): replay_pressed.emit())
	result_box.add_child(replay_button)
	result.hide()
	clock_panel = PanelContainer.new()
	root.add_child(clock_panel)
	clock_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	clock_panel.offset_left = -52
	clock_panel.offset_right = 52
	clock_panel.offset_top = 24
	clock_panel.offset_bottom = 68
	clock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_panel.add_theme_stylebox_override("panel", Sports.glass())
	clock_label = label("", 20)
	clock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_panel.add_child(clock_label)
	clock_panel.hide()
	capture_panel = PanelContainer.new()
	root.add_child(capture_panel)
	capture_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	capture_panel.offset_left = -140
	capture_panel.offset_right = 140
	capture_panel.offset_top = -106
	capture_panel.offset_bottom = -28
	capture_panel.add_theme_stylebox_override("panel", Sports.glass())
	capture_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var capture_box := VBoxContainer.new()
	capture_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capture_panel.add_child(capture_box)
	capture_label = label("", 17)
	capture_box.add_child(capture_label)
	capture_panel.hide()
	ready_button.grab_focus()

func label(value: String, font_size: int) -> Label:
	var item := Label.new()
	item.text = value
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.add_theme_font_size_override("font_size", font_size)
	return item

func centered_panel(dimensions: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -dimensions.x * 0.5
	panel.offset_right = dimensions.x * 0.5
	panel.offset_top = -dimensions.y * 0.5
	panel.offset_bottom = dimensions.y * 0.5
	return panel

func attach_player(player: Node3D) -> void:
	player.focus_missed.connect(show_photo_feedback.bind(false))
	player.state_changed.connect(func(): refresh_capture(player))
	player.caught.connect(func(): refresh_capture(player))
	player.photo_taken.connect(show_photo_feedback.bind(true))

func configure_round(duration: float) -> void:
	instructions.text = tr("Take as many photos as you can in {seconds}s!\nHold left mouse or Space to focus.\nRelease when the focus marks align and turn green.\nLower your phone before they look up!").format({"seconds": ceili(duration)})

func refresh_time(seconds: int) -> void:
	clock_label.text = tr("{minutes}:{seconds}").format({"minutes": seconds / 60, "seconds": "%02d" % (seconds % 60)})

func refresh_capture(player: Node3D) -> void:
	capture_panel.visible = not result.visible and player.eliminated
	if player.raised or player.eliminated:
		focus_ring.clear_feedback()
		feedback_audio.stop()
	if player.eliminated:
		capture_label.text = tr("CAUGHT! You are out.\nPhotos: {count}").format({"count": player.photos})
	else:
		capture_label.text = ""

func show_photo_feedback(success: bool) -> void:
	feedback_audio.stream = SHUTTER_SOUND if success else ERROR_SOUND
	feedback_audio.play()
	focus_ring.show_feedback(success, maxf(0.45, feedback_audio.stream.get_length()))

func show_result(player: Node3D, winners: Array[int], team_photos: int, solo: bool, team_match: bool) -> void:
	focus_ring.clear_feedback()
	feedback_audio.stop()
	capture_panel.hide()
	clock_panel.hide()
	if player.eliminated:
		result_title.text = tr("CAUGHT!")
	elif solo:
		result_title.text = tr("TIME'S UP!")
	elif winners.has(player.team_id):
		result_title.text = tr("TIE!") if winners.size() > 1 else tr("YOU WIN!")
	else:
		result_title.text = tr("NICE TRY!")
	result_detail.text = tr("Your photos: {count}\nTeam photos: {team_count}").format({"count": player.photos, "team_count": team_photos}) if team_match else tr("Your photos: {count}").format({"count": player.photos})
	result.show()
	replay_button.grab_focus()

func reset() -> void:
	intro.hide()
	result.hide()
	capture_panel.hide()
	focus_ring.clear_feedback()
	feedback_audio.stop()
	clock_panel.show()
