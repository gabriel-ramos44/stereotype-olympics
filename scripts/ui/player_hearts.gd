extends Control
const Sports = preload("res://scripts/ui/sports_theme.gd")
var capacity := 3
var health := 3:
	set(value):
		var next := clampi(value, 0, capacity)
		if health != next:
			health = next
			queue_redraw()

func _draw() -> void:
	for i in range(capacity):
		var center := Vector2(15 + i * 33, 12)
		var points := PackedVector2Array()
		for j in range(65):
			var t := TAU * j / 64.0
			points.append(center + Vector2(16 * pow(sin(t), 3), -(13 * cos(t) - 5 * cos(2*t) - 2 * cos(3*t) - cos(4*t))) * 0.65)
		var alive := i < health
		draw_colored_polygon(points, Sports.FESTIVAL_CORAL if alive else Color("e4d7ca"))
		draw_polyline(points, Sports.FESTIVAL_CORAL if alive else Color("897b70"), 1.2, true)
