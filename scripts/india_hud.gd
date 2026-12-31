extends "res://scripts/ui/match_hud.gd"
## Free-for-all details of the India HUD: watching a rival and the final place.
const Championship = preload("res://scripts/multiplayer/championship.gd")
const PLACES := ["1st", "2nd", "3rd", "4th", "5th", "6th"]

func _ready() -> void:
	super()
	arena.watching_changed.connect(func(_actor: CharacterBody3D): set_match_visible(clock.visible))

func refresh_health(value: int) -> void:
	super(value)
	if value <= 0:
		ammo_label.hide()

# The hearts and ammunition belong to the local player, not to the watched rival.
func set_match_visible(value: bool) -> void:
	super(value)
	status.visible = value and arena.watched == arena.player
	ammo_label.visible = ammo_label.visible and arena.player.health > 0

func show_result(won: bool) -> void:
	if result_shown:
		return
	super(won)
	result.note = summary()

func summary() -> String:
	var results: Array = Championship.placed(arena.match_report())
	if results.all(func(entry: Dictionary): return entry.value == 0):
		return tr("Nobody scored")
	for entry in results:
		if arena.actors[entry.slot] == arena.player:
			return "%s\n%s" % [tr("You finished %s") % tr(PLACES[entry.place - 1]), tr_n("%d point", "%d points", entry.value) % entry.value]
	return ""
