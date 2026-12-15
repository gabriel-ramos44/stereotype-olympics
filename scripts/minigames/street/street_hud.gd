extends CanvasLayer

signal ready_requested
signal bots_toggled(enabled: bool)
var overlay: CenterContainer
var title: Label
var help: Label
var ready_button: Button
var bots_button: CheckButton
const HELP := "WASD: move in screen directions\nShift: run · Space: jump · Ctrl: crouch\nLeft click: push · Hold right click: grab\nKeep holding and move to pull\nR: restart · Esc: pause\n\nReach the far sidewalk. Watch both directions!\nCars change lanes. Bikes use the gaps between them.\nVehicles knock you down before sending you back."

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = preload("res://scripts/ui/sports_theme.gd").make_theme()
	add_child(root)
	overlay = CenterContainer.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", preload("res://scripts/ui/sports_theme.gd").panel(Color("8cc8e5"), 0.9))
	overlay.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	column.add_child(title)
	help = Label.new()
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(help)
	bots_button = CheckButton.new()
	bots_button.text = tr("Active bots")
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		bots_button.add_theme_color_override(state, Color("23455c"))
	bots_button.button_pressed = true
	bots_button.toggled.connect(func(value: bool): bots_toggled.emit(value))
	column.add_child(bots_button)
	ready_button = Button.new()
	ready_button.pressed.connect(func(): ready_requested.emit())
	column.add_child(ready_button)
	show_help(true)

func show_help(value: bool) -> void:
	overlay.visible = value
	if value:
		title.text = tr("Street Crossing")
		help.text = tr(HELP)
		bots_button.show()
		ready_button.text = tr("Ready")
		ready_button.grab_focus()

func show_result(winner: int, local_team: int) -> void:
	overlay.show()
	title.text = tr("PHOTO FINISH!") if winner < 0 else (tr("CROSSED!") if winner == local_team else tr("OTHER TEAM FINISHED!"))
	help.text = tr("Race across again?")
	bots_button.hide()
	ready_button.text = tr("Race again")
	ready_button.grab_focus()
