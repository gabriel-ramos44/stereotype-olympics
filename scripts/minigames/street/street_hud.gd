extends CanvasLayer
const Sports = preload("res://scripts/ui/sports_theme.gd")

signal ready_requested
signal bots_toggled(enabled: bool)
var overlay: CenterContainer
var title: Label
var help: Label
var ready_button: Button
var bots_button: CheckButton
var has_started := false
const HELP := "WASD: move in screen directions\nShift: run · Space: jump · Ctrl: crouch\nLeft click: push · Hold right click: grab\nKeep holding and move to pull\nR: restart · Esc: pause\n\nReach the far sidewalk. Watch both directions!\nCars change lanes. Bikes use the gaps between them.\nVehicles knock you down before sending you back."

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Sports.festival_theme()
	add_child(root)
	var scrim := Sports.backdrop(root)
	overlay = CenterContainer.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	overlay.visibility_changed.connect(func(): scrim.visible = overlay.visible)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 460
	overlay.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	column.add_child(Sports.stripes())
	title = Label.new()
	Sports.heading(title, 36)
	column.add_child(title)
	help = Label.new()
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	help.add_theme_font_size_override("font_size", 16)
	column.add_child(help)
	bots_button = CheckButton.new()
	bots_button.text = tr("Active bots")
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		bots_button.add_theme_color_override(state, Sports.FESTIVAL_INK)
	bots_button.button_pressed = true
	bots_button.toggled.connect(func(value: bool): bots_toggled.emit(value))
	column.add_child(bots_button)
	ready_button = Button.new()
	ready_button.custom_minimum_size.y = 48
	ready_button.pressed.connect(func(): ready_requested.emit())
	column.add_child(ready_button)
	show_help(true)

func show_help(value: bool) -> void:
	overlay.visible = value
	if not value:
		has_started = true
	if value:
		title.text = tr("Paused") if has_started else tr("Street Crossing")
		help.text = tr(HELP)
		help.show()
		bots_button.show()
		ready_button.text = tr("Resume") if has_started else tr("Ready")
		ready_button.grab_focus()

func show_result(winner: int, local_team: int, free_for_all := false) -> void:
	overlay.show()
	title.text = tr("PHOTO FINISH!") if winner < 0 else (tr("CROSSED!") if winner == local_team else (tr("SOMEONE ELSE CROSSED!") if free_for_all else tr("OTHER TEAM FINISHED!")))
	help.hide()
	bots_button.hide()
	if not has_meta("online_result"):
		ready_button.text = tr("Race again")
	ready_button.grab_focus()
