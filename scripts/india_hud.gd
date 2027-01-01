extends "res://scripts/ui/match_hud.gd"
## Free-for-all details of the India HUD: watching a rival and the final place.
const Championship = preload("res://scripts/multiplayer/championship.gd")
const PLACES := ["1st", "2nd", "3rd", "4th", "5th", "6th"]
## Online, the name of whoever the camera follows. Practice has no names.
var caption := preload("res://scripts/ui/watched_name.gd").new()

func _ready() -> void:
	super()
	root.add_child(caption)
	arena.watching_changed.connect(func(actor: CharacterBody3D):
		caption.present(arena.names.get(actor.team_id, "") if actor != arena.player else "", actor.team_id)
		set_match_visible(clock.visible))

func _process(delta: float) -> void:
	super(delta)
	caption.visible = clock.visible and not capture_hint.visible

# The hearts and ammunition belong to the local player, not to the watched rival.
func set_match_visible(value: bool) -> void:
	super(value)
	status.visible = value and arena.watched == arena.player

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
