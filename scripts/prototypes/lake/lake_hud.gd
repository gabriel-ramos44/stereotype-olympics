extends CanvasLayer
## Points, time until the bear, vodka left and where the bottle would break. Shows the match; decides nothing.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const Ink = preload("res://scripts/ui/hud_ink.gd")
const Ice = preload("res://scripts/prototypes/lake/ice.gd")
const URGENT := 5.0
var arena: Node3D
var root := Control.new()
var starter := preload("res://scripts/ui/india_clock.gd").new()
var result := preload("res://scripts/ui/match_result.gd").new()
var paint := Control.new()

func _ready() -> void:
	root.theme = Sports.festival_theme()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for item: Control in [paint, starter, result]:
		root.add_child(item)
		item.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paint.draw.connect(draw_match)
	result.set_actions([[tr("Play Again"), arena.start], [tr("Main Menu"), Sports.open_main_menu.bind(self)]])

func reset() -> void:
	result.dismiss()
	paint.show()

func announce(text: String) -> void:
	result.announce(text, true)

func show_result(place: int) -> void:
	paint.hide()
	var won: bool = place == 1 and arena.player.score > 0
	result.present(tr("VICTORY!") if won else tr("NICE TRY!"), won, tr("Place: %d  ·  Points: %d") % [place, arena.player.score])

func _process(_delta: float) -> void:
	if arena.finished:
		return
	var counting: bool = arena.phase == arena.Phase.COUNTDOWN
	starter.update_countdown(arena.phase_left if counting else 0.0, 0.0 if counting else arena.round_clock)
	starter.queue_redraw()
	paint.queue_redraw()

func draw_match() -> void:
	draw_points()
	draw_clock()
	if arena.phase == arena.Phase.COUNTDOWN:
		draw_self()
	if arena.phase == arena.Phase.PLAY and not arena.player.fallen and arena.player.held:
		draw_bottle()

## Everyone's points, each in the own colour. Who is out of the round fades.
func draw_points() -> void:
	var x := 30.0
	for skater in arena.actors:
		var px := 44 if skater == arena.player else 30
		var text := str(skater.score)
		Ink.letters(paint, Vector2(x, 62), text, px, Ink.EMPTY.lightened(0.3) if skater.fallen else skater.color)
		x += Ink.width(text, px) + 26

## Starts are spread around, so the countdown points at the local player.
func draw_self() -> void:
	var at: Vector2 = arena.camera.unproject_position(arena.player.position + Vector3.UP * 2.3) + Vector2(0, 5.0 * sin(arena.phase_left * 7.0))
	var arrow := PackedVector2Array([at, at + Vector2(-17, -24), at + Vector2(17, -24)])
	Ink.fill(paint, Ink.rim(arrow, 5), Ink.INK)
	Ink.fill(paint, arrow, arena.player.color)

func draw_clock() -> void:
	var right := paint.size.x - 28
	if arena.phase == arena.Phase.PLAY and arena.bear_runs == 0 and arena.bear_at < 0.0:
		var urgent: bool = arena.bear_left <= URGENT
		Ink.letters(paint, Vector2(right, 60), str(ceili(arena.bear_left)), 48, Sports.CORAL if urgent else Ink.CREAM, 1.0, 16)
	Ink.letters(paint, Vector2(right, 92), "%d/%d" % [arena.round_index + 1, arena.rounds], 24, Ink.CREAM, 1.0)

func draw_bottle() -> void:
	var player: Node3D = arena.player
	var at: Vector2 = arena.camera.unproject_position(player.position + Vector3.UP * 2.3)
	var step := 11.0
	var from := at - Vector2(arena.bottle_size * step * 0.5, 5)
	paint.draw_rect(Rect2(from - Vector2(3, 3), Vector2(arena.bottle_size * step + 5, 16)), Ink.INK)
	for i in arena.bottle_size:
		paint.draw_rect(Rect2(from + Vector2(i * step, 0), Vector2(step - 1, 10)), Color("58c8f0") if i < player.vodka else Ink.EMPTY)
	for plate in arena.ice.splash(Ice.to_plane(arena.landing(player)), arena.SPLASH):
		var outline := PackedVector2Array()
		for corner in plate.shape:
			outline.append(arena.camera.unproject_position(Ice.to_floor(plate.center + (corner - plate.center) * 0.88)))
		outline.append(outline[0])
		paint.draw_polyline(outline, Ink.INK, 7, true)
		paint.draw_polyline(outline, Ink.YELLOW, 3, true)
