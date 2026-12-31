extends Control

const Sports = preload("res://scripts/ui/sports_theme.gd")
const Ink = preload("res://scripts/ui/hud_ink.gd")
const Points = preload("res://scripts/ui/match_points.gd")
const SHADOW := Color("09182a80")
const MARGIN := 24.0
const BAR_Y := 65.0
const NAME_WIDTH := 320.0
var hearts := preload("res://scripts/ui/player_hearts.gd").new()
var clock := preload("res://scripts/ui/india_clock.gd").new()
var track := Sports.festival_panel(Sports.INK, 7)
var hollow := Sports.festival_panel(Ink.EMPTY, 4)
var fill := Sports.festival_panel(Ink.TEAL, 4)
var meter := Control.new()
var body := PackedVector2Array()
var body_rim := PackedVector2Array()
var charge := 1.0
var count := ""
var watching := false
var watched_name := ""

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clock.announce_start = false
	add_child(clock)
	clock.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(hearts)
	hearts.mouse_filter = MOUSE_FILTER_IGNORE
	hearts.position = Vector2(MARGIN, MARGIN)
	hearts.size = hearts.extent()
	for style in [track, hollow, fill]:
		style.shadow_size = 0
		style.shadow_offset = Vector2.ZERO
	add_child(meter)
	meter.position = Vector2(MARGIN + 4, BAR_Y + 4)
	meter.size = Vector2(hearts.size.x - 8, 7)
	meter.mouse_filter = MOUSE_FILTER_IGNORE
	meter.draw.connect(draw_meter)
	# Shoulders with a flat base. The head is a circle.
	for i in 17:
		body.append(Vector2(cos(PI + PI * i / 16.0) * 8.5, sin(PI + PI * i / 16.0) * 9.5))
	body_rim = Ink.rim(body, 3.5)
	resized.connect(queue_redraw)

func set_standings(health: int, survivors: int, total: int) -> void:
	hearts.health = health
	hearts.visible = health > 0
	meter.visible = hearts.visible
	count = tr("%d/%d") % [survivors, total]
	queue_redraw()

## Once out, the name of whoever the camera follows. Practice has no names.
func set_watched(active: bool, player_name := "") -> void:
	watching = active
	watched_name = player_name
	queue_redraw()

func set_charge(value: float) -> void:
	charge = clampf(value, 0.0, 1.0)
	meter.queue_redraw()

func draw_meter() -> void:
	meter.draw_style_box(track, Rect2(Vector2.ZERO, meter.size).grow(4))
	meter.draw_style_box(hollow, Rect2(Vector2.ZERO, meter.size))
	if charge > 0.0:
		meter.draw_style_box(fill, Rect2(0, 0, meter.size.x * charge, meter.size.y))

func draw_people(at: Vector2) -> void:
	for dx in [0, 17]:
		draw_circle(at + Vector2(dx, -15), 9.5, Ink.INK, true, -1, true)
		Ink.fill_at(self, body_rim, at + Vector2(dx, 3), Ink.INK)
	for dx in [0, 17]:
		draw_circle(at + Vector2(dx, -15), 6, Ink.CREAM, true, -1, true)
		Ink.fill_at(self, body, at + Vector2(dx, 3), Ink.CREAM)

func _draw() -> void:
	var right := size.x - MARGIN - 6
	Ink.letters(self, Vector2(right, 58), count, 34, Ink.CREAM, 1.0, 13)
	draw_people(Vector2(right - Ink.width(count, 34) - 34, 54))
	if watching and not watched_name.is_empty():
		var label := Points.fit(watched_name, 30, NAME_WIDTH)
		Ink.letters(self, Vector2(size.x * 0.5, size.y - 40), label[0], label[1], Ink.CREAM, 0.5)
	if hearts.visible:
		draw_circle(size * 0.5, 4, SHADOW, true, -1, true)
		draw_circle(size * 0.5, 2.5, Sports.PALE, true, -1, true)
