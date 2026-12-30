extends CanvasLayer
const Sports = preload("res://scripts/ui/sports_theme.gd")

signal ready_requested
signal bots_toggled(enabled: bool)
var overlay: CenterContainer
var crosshair: Label
var ready_button: Button
var title: Label
var has_started := false

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Sports.festival_theme()
	add_child(root)
	crosshair = Label.new()
	crosshair.text = "·"
	crosshair.add_theme_font_size_override("font_size", 32)
	crosshair.add_theme_color_override("font_color", Color.WHITE)
	crosshair.add_theme_color_override("font_shadow_color", Sports.FESTIVAL_INK)
	crosshair.add_theme_constant_override("shadow_offset_y", 2)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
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
	title.text = tr("Push Playground")
	Sports.heading(title, 38)
	column.add_child(title)
	var help := Label.new()
	help.text = tr("WASD: move · Mouse: look\nShift: sprint · Space: jump · Ctrl: crouch\nLeft click: push · Hold right click: grab\nRelease right click to let go\nR: reset positions · Esc: pause\n\nGrabs are brief and slow both runners.")
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	help.add_theme_font_size_override("font_size", 16)
	column.add_child(help)
	var bots := CheckButton.new()
	bots.text = tr("Active bots")
	bots.add_theme_color_override("font_color", Sports.FESTIVAL_INK)
	bots.add_theme_color_override("font_hover_color", Sports.FESTIVAL_INK)
	bots.add_theme_color_override("font_pressed_color", Sports.FESTIVAL_INK)
	bots.button_pressed = true
	bots.toggled.connect(func(value: bool): bots_toggled.emit(value))
	column.add_child(bots)
	ready_button = Button.new()
	ready_button.text = tr("Ready")
	ready_button.custom_minimum_size.y = 48
	ready_button.pressed.connect(func(): ready_requested.emit())
	column.add_child(ready_button)
	show_help(true)

func show_help(value: bool) -> void:
	overlay.visible = value
	crosshair.visible = not value
	if not value:
		has_started = true
	if value:
		title.text = tr("Paused") if has_started else tr("Push Playground")
		ready_button.text = tr("Resume") if has_started else tr("Ready")
		ready_button.grab_focus()
