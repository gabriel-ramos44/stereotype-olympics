extends CanvasLayer

signal ready_requested
signal bots_toggled(enabled: bool)
var overlay: CenterContainer
var crosshair: Label
var ready_button: Button

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = preload("res://scripts/ui/sports_theme.gd").make_theme()
	add_child(root)
	crosshair = Label.new()
	crosshair.text = "·"
	crosshair.add_theme_font_size_override("font_size", 32)
	crosshair.add_theme_color_override("font_color", Color.WHITE)
	crosshair.add_theme_color_override("font_shadow_color", Color("23455c"))
	crosshair.add_theme_constant_override("shadow_offset_y", 2)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	overlay = CenterContainer.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", preload("res://scripts/ui/sports_theme.gd").panel(Color("8cc8e5"), 0.88))
	overlay.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var title := Label.new()
	title.text = tr("Push Playground")
	title.add_theme_font_size_override("font_size", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var help := Label.new()
	help.text = tr("WASD: move · Mouse: look\nShift: sprint · Space: jump · Ctrl: crouch\nLeft click: push · Hold right click: grab\nRelease right click to let go\nR: reset positions · Esc: pause\n\nGrabs are brief and slow both runners.")
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(help)
	var bots := CheckButton.new()
	bots.text = tr("Active bots")
	bots.add_theme_color_override("font_color", Color("23455c"))
	bots.add_theme_color_override("font_hover_color", Color("23455c"))
	bots.add_theme_color_override("font_pressed_color", Color("23455c"))
	bots.button_pressed = true
	bots.toggled.connect(func(value: bool): bots_toggled.emit(value))
	column.add_child(bots)
	ready_button = Button.new()
	ready_button.text = tr("Ready")
	ready_button.pressed.connect(func(): ready_requested.emit())
	column.add_child(ready_button)
	show_help(true)

func show_help(value: bool) -> void:
	overlay.visible = value
	crosshair.visible = not value
	if value:
		ready_button.grab_focus()
