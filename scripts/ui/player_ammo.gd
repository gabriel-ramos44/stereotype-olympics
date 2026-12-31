extends Control
const Ink = preload("res://scripts/ui/hud_ink.gd")
const UNIT := 0.82
const STEP := 25.5
const BORDER := 3.0
const FIRST := Vector2(13, 16)
const EXTENT := Vector2(128, 29)
const FULL := Color("b5713f")
const CAPACITY := 5
## Drawn heights while the emergency supply grows back.
const REFILL_STEPS := 60
var ammo := 4:
	set(value):
		var next := clampi(value, 0, CAPACITY)
		if ammo != next:
			var regrown := ammo == 0 and next == 1 and refill > 0.8
			ammo = next
			refill = 0.0
			if regrown:
				bounce()
			queue_redraw()
## Share of the emergency supply already back, from 0 to 1. It fills the first icon.
var refill := 0.0:
	set(value):
		var next := snappedf(clampf(value, 0.0, 1.0), 1.0 / REFILL_STEPS)
		if refill != next:
			refill = next
			queue_redraw()
var pop := 0.0
var pop_motion: Tween
var silhouette := PackedVector2Array()
var outline := PackedVector2Array()

func _ready() -> void:
	silhouette = PackedVector2Array([Vector2(-9,9), Vector2(-11,5), Vector2(-10,2), Vector2(-6,0), Vector2(-8,-3), Vector2(-7,-6), Vector2(-3,-8), Vector2(-4,-10), Vector2(-1,-11), Vector2(1,-15), Vector2(3,-12), Vector2(2,-9), Vector2(6,-8), Vector2(7,-5), Vector2(5,-3), Vector2(9,-1), Vector2(10,2), Vector2(8,4), Vector2(11,6), Vector2(10,9), Vector2(5,11), Vector2(-5,11)])
	for iteration in range(2):
		var rounded := PackedVector2Array()
		for i in range(silhouette.size()):
			var a := silhouette[i]
			var b := silhouette[(i + 1) % silhouette.size()]
			rounded.append(a.lerp(b, 0.25))
			rounded.append(a.lerp(b, 0.75))
		silhouette = rounded
	for i in silhouette.size():
		silhouette[i] *= UNIT
	outline = Ink.rim(silhouette, BORDER)
	queue_redraw()

func bounce() -> void:
	if pop_motion:
		pop_motion.kill()
	pop_motion = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	pop_motion.tween_method(show_pop, 1.0, 0.0, 0.32)

func show_pop(value: float) -> void:
	pop = value
	queue_redraw()

func _draw() -> void:
	for i in CAPACITY:
		if i > 0 or (pop <= 0.0 and refill <= 0.0):
			Ink.icon(self, silhouette, outline, FIRST + Vector2(STEP * i, 0), FULL if i < ammo else Ink.EMPTY)
	if pop > 0.0 and ammo > 0:
		draw_set_transform(FIRST, 0, Vector2.ONE * (1.0 + 0.45 * sin(pop * PI)))
		Ink.fill(self, outline, Ink.INK)
		Ink.fill(self, silhouette, FULL.lerp(Ink.YELLOW, pop))
		draw_set_transform(Vector2.ZERO)
	elif refill > 0.0:
		draw_refill()

func draw_refill() -> void:
	Ink.icon(self, silhouette, outline, FIRST, Ink.EMPTY)
	var area := Rect2(silhouette[0], Vector2.ZERO)
	for point in silhouette:
		area = area.expand(point)
	var level := lerpf(area.end.y, area.position.y, refill)
	var below := PackedVector2Array([Vector2(area.position.x, level), Vector2(area.end.x, level), area.end, Vector2(area.position.x, area.end.y)])
	for piece in Geometry2D.intersect_polygons(silhouette, below):
		Ink.fill_at(self, piece, FIRST, FULL)
