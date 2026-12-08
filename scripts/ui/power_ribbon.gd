extends Control

var amount := 0.0:
	set(value):
		var next := clampf(value, 0, 1)
		if amount != next:
			amount = next
			queue_redraw()

func point(t: float) -> Vector2:
	# Shallow curved ribbon, thin at its origin and broad at full power.
	return Vector2(10 + 212 * t, 12 + 64 * t - 40 * t * t)

func power_color(t: float) -> Color:
	var colors := [Color("78ed45"), Color("e8ef3f"), Color("ffad32"), Color("f04d40")]
	var index := mini(2, int(t * 3))
	return colors[index].lerp(colors[index + 1], clampf(t * 3 - index, 0, 1))

func _draw() -> void:
	if amount > 0:
		var glow := PackedVector2Array()
		for j in range(41):
			glow.append(point(amount * j / 40.0))
		draw_polyline(glow, Color(power_color(amount), 0.08), 22, true)
	for i in range(80):
		var t := float(i) / 80
		var next := float(i + 1) / 80
		var a := point(t)
		var b := point(next)
		var normal := Vector2(-(b - a).y, (b - a).x).normalized()
		var width := lerpf(1.5, 8.0, t)
		var next_width := lerpf(1.5, 8.0, next)
		var filled := next <= amount
		var color := power_color(t) if filled else Color(0.83, 0.95, 1, 0.18)
		color.a = 0.88 if filled else 0.18
		draw_colored_polygon(PackedVector2Array([a - normal * width, b - normal * next_width, b + normal * next_width, a + normal * width]), color)
		draw_line(a - normal * width, b - normal * next_width, Color(1, 1, 1, 0.55 if filled else 0.2), 1, true)
	var cap := point(amount)
	if amount > 0:
		draw_line(cap + Vector2(0, -10), cap + Vector2(0, 10), Color(1, 1, 1, 0.8), 2, true)
