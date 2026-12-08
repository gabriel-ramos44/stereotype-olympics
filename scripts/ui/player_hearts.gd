extends Control
const Sports = preload("res://scripts/ui/sports_theme.gd")
var health := 3:
	set(value):
		var next := clampi(value, 0, 3)
		if health != next:
			health = next
			queue_redraw()

func _draw() -> void:
	var glass := Sports.panel(Color(0.7, 0.91, 1, 0.5), 0.22)
	glass.set_corner_radius_all(28)
	glass.shadow_size = 3
	draw_style_box(glass, Rect2(Vector2.ZERO, size))
	var shine := Sports.panel(Color(1, 1, 1, 0), 0.12)
	shine.set_border_width_all(0)
	shine.set_corner_radius_all(22)
	draw_style_box(shine, Rect2(6, 4, size.x - 12, size.y * 0.42))
	for i in range(3):
		var center := Vector2(31 + i * 47, 28)
		var points := PackedVector2Array()
		for j in range(65):
			var t := TAU * j / 64.0
			points.append(center + Vector2(16 * pow(sin(t), 3), -(13 * cos(t) - 5 * cos(2*t) - 2 * cos(3*t) - cos(4*t))) * 0.9)
		var alive := i < health
		draw_colored_polygon(points, Color(0.98, 0.28, 0.38, 0.86) if alive else Color(0.3, 0.5, 0.6, 0.14))
		draw_polyline(points, Color(1, 1, 1, 0.85 if alive else 0.32), 1.3, true)
		if alive:
			draw_arc(center + Vector2(-6, -5), 4, PI, TAU * 0.9, 12, Color(1, 1, 1, 0.65), 2, true)
