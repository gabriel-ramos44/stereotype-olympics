extends CanvasLayer
## Hearts, gold, clock and the sight with its reload. Shows the match; decides nothing.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const Ink = preload("res://scripts/ui/hud_ink.gd")
var arena: Node3D
var root := Control.new()
var hearts := preload("res://scripts/ui/player_hearts.gd").new()
var clock := preload("res://scripts/ui/india_clock.gd").new()
var result := preload("res://scripts/ui/match_result.gd").new()
var paint := Control.new()
var shown_gold := 0
var gain := 0
var gain_left := 0.0
var hit_left := 0.0
var hit_sunk := false

func _ready() -> void:
	root.theme = Sports.festival_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for item: Control in [paint, clock, result]:
		root.add_child(item)
		item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hearts)
	hearts.position = Vector2(24, 24)
	hearts.size = hearts.extent()
	paint.draw.connect(draw_match)
	result.set_actions([[tr("Play Again"), arena.start], [tr("Main Menu"), Sports.open_main_menu.bind(self)]])

func reset() -> void:
	result.dismiss()
	shown_gold = 0
	gain_left = 0.0
	hit_left = 0.0
	show_match(true)

func show_match(value: bool) -> void:
	for item: Control in [paint, clock, hearts]:
		item.visible = value

func announce(text: String) -> void:
	result.announce(text, true)

func mark_hit(sunk: bool) -> void:
	hit_left = 0.35
	hit_sunk = sunk

func show_result(place: int) -> void:
	show_match(false)
	var won: bool = place == 1 and arena.player.gold > 0
	result.present(tr("VICTORY!") if won else tr("NICE TRY!"), won, tr("Place: %d  ·  Gold: %d") % [place, arena.player.gold])

func _process(delta: float) -> void:
	if arena.finished:
		return
	clock.refresh(arena.countdown_left, arena.time_left, arena.round_duration)
	hearts.health = arena.player.health
	if arena.player.gold != shown_gold:
		gain = arena.player.gold - shown_gold + (gain if gain_left > 0.6 else 0)
		shown_gold = arena.player.gold
		gain_left = 1.2
	gain_left = maxf(0.0, gain_left - delta)
	hit_left = maxf(0.0, hit_left - delta)
	paint.queue_redraw()

func draw_match() -> void:
	var coin := Vector2(43, 88)
	paint.draw_circle(coin, 18.5, Ink.INK, true, -1, true)
	paint.draw_circle(coin, 15, Ink.YELLOW, true, -1, true)
	paint.draw_circle(coin, 9.5, Color("e0a520"), false, 2.5, true)
	Ink.letters(paint, Vector2(72, 101), str(shown_gold), 36, Ink.CREAM)
	if gain_left > 0.0 and gain != 0:
		var tint := Ink.YELLOW if gain > 0 else Sports.FESTIVAL_CORAL
		Ink.letters(paint, Vector2(84 + Ink.width(str(shown_gold), 36), 99), "%+d" % gain, 26, tint)
	var middle := paint.size * 0.5
	if arena.player.sunk > 0.0:
		Ink.letters(paint, middle, str(ceili(arena.player.sunk)), 72, Ink.CREAM, 0.5, 20)
		return
	if arena.countdown_left > 0.0:
		return
	var loaded: float = 1.0 - arena.player.reload / arena.player.RELOAD
	paint.draw_circle(middle, 5, Ink.INK, true, -1, true)
	paint.draw_circle(middle, 3, Ink.CREAM, true, -1, true)
	paint.draw_arc(middle, 16, 0, TAU, 40, Color(Ink.INK, 0.8), 6, true)
	paint.draw_arc(middle, 16, -PI * 0.5, -PI * 0.5 + TAU * loaded, 40, Ink.CREAM if loaded >= 1.0 else Ink.YELLOW, 3, true)
	if hit_left > 0.0:
		for corner in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			paint.draw_line(middle + corner * 14, middle + corner * 24, Ink.INK, 8, true)
			paint.draw_line(middle + corner * 15, middle + corner * 23, Sports.FESTIVAL_CORAL if hit_sunk else Ink.CREAM, 4, true)
