extends CanvasLayer
## Race indicators, remaining time and result lettering of the kangaroo races.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const PLACES := ["1st", "2nd", "3rd", "4th", "5th", "6th"]
const CLOCK_SIZE := 144.0

signal restart_requested
var race_hud := preload("res://scripts/minigames/kangaroo/presentation/outback_hud.gd").new()
var clock := preload("res://scripts/ui/india_clock.gd").new()
var result := preload("res://scripts/ui/match_result.gd").new()
var caption := preload("res://scripts/ui/watched_name.gd").new()

func _ready() -> void:
	add_child(race_hud)
	# The top centre belongs to the progress bar, so the clock takes the free corner.
	clock.announce_start = false
	add_child(clock)
	clock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	clock.offset_left = -CLOCK_SIZE
	clock.offset_bottom = CLOCK_SIZE
	add_child(caption)
	add_child(result)
	result.set_actions([[tr("Race Again"),restart_requested.emit],[tr("Main Menu"),Sports.open_main_menu.bind(self)]])

func start() -> void:
	result.dismiss()
	caption.present("")
	race_hud.show()
	clock.show()

func announce_place(place: int) -> void:
	result.announce(tr("%s!") % tr(PLACES[place-1]).to_upper(),place == 1)

func show_result(place: int, crossed: bool, everyone: bool) -> void:
	race_hud.hide()
	clock.hide()
	caption.present("")
	result.present(tr("FINISH!") if everyone else tr("TIME'S UP!"),crossed and place == 1,tr("You finished %s") % tr(PLACES[place-1]) if crossed else tr("You did not finish"))
