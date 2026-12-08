extends Control
const Sports = preload("res://scripts/ui/sports_theme.gd")
const CAPACITY := 5
var ammo := 4:
	set(value):
		var next := clampi(value, 0, CAPACITY)
		if ammo != next:
			ammo = next
			queue_redraw()
var silhouette := PackedVector2Array()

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
	queue_redraw()

func _draw() -> void:
	draw_style_box(Sports.glass(), Rect2(Vector2.ZERO, size))
	draw_style_box(Sports.glass_shine(), Rect2(6, 4, size.x - 12, size.y * 0.42))
	for i in range(CAPACITY):
		var points := PackedVector2Array()
		var center := Vector2(23 + i * 27.5, 25)
		for point in silhouette:
			points.append(center + point)
		var full := i < ammo
		draw_colored_polygon(points, Color(0.46, 0.25, 0.14, 0.92) if full else Color(0.3, 0.5, 0.6, 0.12))
		if not points.is_empty():
			points.append(points[0])
			draw_polyline(points, Color(1, 1, 1, 0.85 if full else 0.32), 1.1, true)
		if full:
			draw_line(center + Vector2(-5, 3), center + Vector2(5, 4), Color(0.95, 0.72, 0.49, 0.55), 1.2, true)
			draw_arc(center + Vector2(-2, -3), 3, PI, TAU * 0.83, 10, Color(1, 0.87, 0.7, 0.65), 1.3, true)
