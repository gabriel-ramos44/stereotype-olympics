extends Control

var progress := 1.0:
	set(value):
		progress = clampf(value, 0, 1)
		queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	draw_arc(center, 25, -PI / 2, PI * 1.5, 64, Color("d9ecf5"), 6, true)
	if progress > 0:
		draw_arc(center, 25, -PI / 2, -PI / 2 + TAU * progress, 64, Color("208fca"), 6, true)
	if progress >= 1:
		draw_polyline(PackedVector2Array([center + Vector2(-9, 0), center + Vector2(-2, 7), center + Vector2(11, -8)]), Color("208fca"), 3, true)
