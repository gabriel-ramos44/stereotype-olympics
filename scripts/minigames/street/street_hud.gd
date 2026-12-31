extends CanvasLayer
const Sports = preload("res://scripts/ui/sports_theme.gd")

signal ready_requested
signal bots_toggled(enabled: bool)
signal restart_requested
const PLACES := ["1st", "2nd", "3rd", "4th", "5th", "6th"]
var clock := preload("res://scripts/ui/india_clock.gd").new()
var result := preload("res://scripts/ui/match_result.gd").new()
var sidebar := preload("res://scripts/ui/match_sidebar.gd").new()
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
	clock.announce_start = false
	root.add_child(clock)
	clock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	title.text = tr("Street Crossing")
	Sports.heading(title, 36)
	column.add_child(title)
	help = Label.new()
	help.text = tr(HELP)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	help.add_theme_font_size_override("font_size", 16)
	column.add_child(help)
	bots_button = CheckButton.new()
	bots_button.text = tr("Active bots")
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		bots_button.add_theme_color_override(state, Sports.FESTIVAL_INK)
	bots_button.button_pressed = true
	bots_button.toggled.connect(func(value: bool):
		sidebar.rename(2,tr("Bots: On") if value else tr("Bots: Off"))
		bots_toggled.emit(value))
	column.add_child(bots_button)
	ready_button = Button.new()
	ready_button.text = tr("Ready")
	ready_button.custom_minimum_size.y = 48
	ready_button.pressed.connect(func(): ready_requested.emit())
	column.add_child(ready_button)
	var home := [tr("Main Menu"),Sports.open_main_menu.bind(self)]
	root.add_child(sidebar)
	# The pause keeps the controls and leaves out the introduction.
	sidebar.setup(tr("Paused"),[[tr("Resume"),ready_requested.emit],[tr("Restart"),restart_requested.emit],[tr("Bots: On"),toggle_bots],home],help.text.get_slice("\n\n",0))
	root.add_child(result)
	result.set_actions([[tr("Race Again"),ready_requested.emit],home])
	show_help(true)

func toggle_bots() -> void:
	bots_button.button_pressed = not bots_button.button_pressed

func show_help(value: bool) -> void:
	result.dismiss()
	clock.visible = not value
	if not value:
		has_started = true
	overlay.visible = value and not has_started
	if overlay.visible:
		ready_button.grab_focus()
	if value and has_started:
		sidebar.open()
	else:
		sidebar.close()

func announce_place(place: int) -> void:
	result.announce(tr("%s!") % tr(PLACES[place - 1]).to_upper(), place == 1)

func show_result(place: int, crossed: bool, everyone: bool) -> void:
	clock.hide()
	result.present(tr("FINISH!") if everyone else tr("TIME'S UP!"), crossed and place == 1, tr("You finished %s") % tr(PLACES[place - 1]) if crossed else tr("You did not finish"))