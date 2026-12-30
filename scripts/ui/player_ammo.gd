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
	for i in range(CAPACITY):
		var points := PackedVector2Array()
		var center := Vector2(10 + i * 20, 12)
		for point in silhouette:
			points.append(center + point * 0.64)
		var full := i < ammo
		draw_colored_polygon(points, Color("86512d") if full else Color("e4d7ca"))
		if not points.is_empty():
			points.append(points[0])
			draw_polyline(points, Color("86512d") if full else Color("897b70"), 1.1, true)
