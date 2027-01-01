extends CanvasLayer
const Sports = preload("res://scripts/ui/sports_theme.gd")

signal ready_requested
signal bots_toggled(enabled: bool)
signal restart_requested
const PLACES := ["1st", "2nd", "3rd", "4th", "5th", "6th"]
var clock := preload("res://scripts/ui/india_clock.gd").new()
var result := preload("res://scripts/ui/match_result.gd").new()
var sidebar := preload("res://scripts/ui/match_sidebar.gd").new()
var caption := preload("res://scripts/ui/watched_name.gd").new()
var bots_on := true
var has_started := false
const CONTROLS := "WASD: move in screen directions\nShift: run · Space: jump · Ctrl: crouch\nLeft click: push · Hold right click: grab\nKeep holding and move to pull\nR: restart · Esc: pause"
func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Sports.festival_theme()
	add_child(root)
	clock.announce_start = false
	root.add_child(clock)
	clock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var home := [tr("Main Menu"),Sports.open_main_menu.bind(self)]
	root.add_child(caption)
	root.add_child(sidebar)
	sidebar.setup(tr("Paused"),[[tr("Resume"),ready_requested.emit],[tr("Restart"),restart_requested.emit],[tr("Bots: On"),toggle_bots],home],tr(CONTROLS))
	root.add_child(result)
	result.set_actions([[tr("Race Again"),ready_requested.emit],home])
	show_help(true)

func toggle_bots() -> void:
	bots_on = not bots_on
	sidebar.rename(2,tr("Bots: On") if bots_on else tr("Bots: Off"))
	bots_toggled.emit(bots_on)

func show_help(value: bool) -> void:
	result.dismiss()
	clock.visible = not value
	if not value:
		has_started = true
	if value and has_started:
		sidebar.open()
	else:
		sidebar.close()

func announce_place(place: int) -> void:
	result.announce(tr("%s!") % tr(PLACES[place - 1]).to_upper(), place == 1)

func show_result(place: int, crossed: bool, everyone: bool) -> void:
	clock.hide()
	caption.present("")
	result.present(tr("FINISH!") if everyone else tr("TIME'S UP!"), crossed and place == 1, tr("You finished %s") % tr(PLACES[place - 1]) if crossed else tr("You did not finish"))