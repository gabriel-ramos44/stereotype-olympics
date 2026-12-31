extends Control
const Ink = preload("res://scripts/ui/hud_ink.gd")
const Sports = preload("res://scripts/ui/sports_theme.gd")
const UNIT := 0.92
const STEP := 38.0
const BORDER := 3.5
const FIRST := Vector2(18.5, 15)
const HEIGHT := 35.0
static var shape := PackedVector2Array()
static var outline := PackedVector2Array()
var capacity := 3
var health := 3:
	set(value):
		var next := clampi(value, 0, capacity)
		if health != next:
			health = next
			queue_redraw()

func _init() -> void:
	if not shape.is_empty():
		return
	for i in 64:
		var t := TAU * i / 64.0
		shape.append(Vector2(16 * pow(sin(t), 3), -(13 * cos(t) - 5 * cos(2*t) - 2 * cos(3*t) - cos(4*t))) * UNIT)
	outline = Ink.rim(shape, BORDER)

func extent() -> Vector2:
	return Vector2(FIRST.x * 2 + STEP * (capacity - 1), HEIGHT)

func _draw() -> void:
	for i in capacity:
		var center := FIRST + Vector2(STEP * i, 0)
		var alive := i < health
		Ink.icon(self, shape, outline, center, Sports.FESTIVAL_CORAL if alive else Ink.EMPTY)
		if alive:
			draw_circle(center + Vector2(-7, -6) * UNIT, 2.4, Color(1, 1, 1, 0.75), true, -1, true)
