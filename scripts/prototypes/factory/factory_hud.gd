extends CanvasLayer
## Points, phase clock, current order and what each button would reach. Shows the match; decides nothing.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const Ink = preload("res://scripts/ui/hud_ink.gd")
const Kit = preload("res://scripts/prototypes/factory/kit.gd")
const URGENT := 3.0
var arena: Node3D
var root := Control.new()
var starter := preload("res://scripts/ui/india_clock.gd").new()
var result := preload("res://scripts/ui/match_result.gd").new()
var paint := Control.new()
var shapes: Array[PackedVector2Array] = []
var outlines: Array[PackedVector2Array] = []
var clock := 0.0
var gain_left := 0.0
var shown := 0
var gain := 0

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
	var round_shape := PackedVector2Array()
	for i in 28:
		round_shape.append(Vector2.from_angle(TAU * i / 28.0) * 15)
	var square := PackedVector2Array([Vector2(-13, -13), Vector2(13, -13), Vector2(13, 13), Vector2(-13, 13)])
	var triangle := PackedVector2Array([Vector2(0, -15), Vector2(16, 12), Vector2(-16, 12)])
	var plus := PackedVector2Array([Vector2(-5, -15), Vector2(5, -15), Vector2(5, -5), Vector2(15, -5), Vector2(15, 5), Vector2(5, 5), Vector2(5, 15), Vector2(-5, 15), Vector2(-5, 5), Vector2(-15, 5), Vector2(-15, -5), Vector2(-5, -5)])
	shapes.assign([round_shape, square, triangle, round_shape, plus])
	for shape in shapes:
		outlines.append(Ink.rim(shape, 4.0))

func reset() -> void:
	result.dismiss()
	paint.show()
	shown = 0
	gain_left = 0.0

func announce(text: String) -> void:
	result.announce(text, true)

func show_result(place: int) -> void:
	paint.hide()
	var won: bool = place == 1 and arena.player.score > 0
	result.present(tr("VICTORY!") if won else tr("NICE TRY!"), won, tr("Place: %d  ·  Points: %d") % [place, arena.player.score])

func _process(delta: float) -> void:
	if arena.finished:
		return
	clock += delta
	gain_left = maxf(0.0, gain_left - delta)
	if arena.player.score != shown:
		gain = arena.player.score - shown
		shown = arena.player.score
		gain_left = 1.0
	var counting: bool = arena.phase == arena.Phase.COUNTDOWN
	starter.update_countdown(arena.phase_left if counting else 0.0, 0.0 if counting else arena.closed_time - arena.phase_left if arena.phase == arena.Phase.CLOSED and arena.round_index == 0 else 9.0)
	starter.queue_redraw()
	paint.queue_redraw()

func draw_match() -> void:
	var crate := PackedVector2Array([Vector2(-15, -13), Vector2(15, -13), Vector2(15, 13), Vector2(-15, 13)])
	Ink.icon(paint, crate, Ink.rim(crate, 4.0), Vector2(44, 46), arena.player.color)
	paint.draw_line(Vector2(29, 42), Vector2(59, 42), Ink.INK, 3)
	Ink.letters(paint, Vector2(74, 60), str(shown), 40, Ink.CREAM)
	if gain_left > 0.0:
		Ink.letters(paint, Vector2(86 + Ink.width(str(shown), 40), 58), "+%d" % gain, 28, Ink.YELLOW)
	draw_clock()
	if arena.phase in [arena.Phase.COUNTDOWN, arena.Phase.CLOSED]:
		draw_order()
	if arena.phase in [arena.Phase.CLOSED, arena.Phase.OPEN]:
		draw_targets()

## On the right, because the middle of the top belongs to the opposite station.
func draw_clock() -> void:
	var right := paint.size.x - 28
	if arena.phase in [arena.Phase.CLOSED, arena.Phase.OPEN]:
		var left: float = arena.phase_left
		var urgent := left <= URGENT
		var grow := 1.0 + (0.18 * pow(fposmod(left, 1.0), 4) if urgent else 0.0)
		paint.draw_set_transform(Vector2(right, 46), 0, Vector2.ONE * grow)
		Ink.letters(paint, Vector2(0, 14), str(ceili(left)), 48, Sports.CORAL if urgent else Ink.CREAM, 1.0, 16)
		paint.draw_set_transform(Vector2.ZERO)
	Ink.letters(paint, Vector2(right, 92), "%d/%d" % [arena.round_index + 1, arena.rounds], 24, Ink.CREAM, 1.0)

func draw_part(kind: int, at: Vector2, color: Color) -> void:
	Ink.icon(paint, shapes[kind], outlines[kind], at, color)
	if kind == 3:
		paint.draw_circle(at, 6.5, Ink.INK, true, -1, true)

func draw_order() -> void:
	var station: Node3D = arena.stations[arena.player.slot]
	var at: Vector2 = arena.camera.unproject_position(station.machine_top()) + Vector2(0, -52)
	var order: Array = station.orders[station.order % station.orders.size()]
	for i in 3:
		var place := at + Vector2((i - 1) * 46, 0)
		var done: bool = station.filled[i]
		draw_part(order[i], place, Ink.EMPTY if done else Kit.COLORS[order[i]])
		if done:
			paint.draw_polyline(PackedVector2Array([place + Vector2(-9, 0), place + Vector2(-2, 8), place + Vector2(11, -9)]), Ink.CREAM, 5, true)

func draw_targets() -> void:
	var worker: Node3D = arena.player
	var target: Dictionary = arena.target_of(worker)
	if target.has("at"):
		var at: Vector2 = arena.camera.unproject_position(target.at)
		var wave := 2.0 * sin(clock * 9.0)
		paint.draw_arc(at, 24 + wave, 0, TAU, 36, Ink.INK, 8, true)
		paint.draw_arc(at, 24 + wave, 0, TAU, 36, Ink.YELLOW, 4, true)
		if target.kind == "clear":
			var done: float = arena.stations[worker.slot].clearing / arena.stations[worker.slot].CLEAR_TIME
			paint.draw_arc(at, 24 + wave, -PI * 0.5, -PI * 0.5 + TAU * done, 36, Ink.TEAL, 8, true)
	if worker.part >= 0 and arena.junk_enabled and worker.aim >= 0:
		var at: Vector2 = arena.camera.unproject_position(arena.stations[worker.aim].machine_top())
		for color: Color in [Ink.INK, Sports.CORAL]:
			var thick := 9.0 if color == Ink.INK else 4.0
			paint.draw_arc(at, 19, 0, TAU, 32, color, thick, true)
			for i in 4:
				var axis := Vector2.from_angle(PI * 0.5 * i)
				paint.draw_line(at + axis * 13, at + axis * 28, color, thick, true)
