extends "res://scripts/ui/sports_countdown.gd"
var remaining := 0.0
var fraction := 1.0
var announce_start := true

func refresh(countdown: float, seconds: float, duration: int) -> void:
	update_countdown(countdown,duration-seconds)
	remaining = seconds
	fraction = clampf(seconds/duration,0,1)
	queue_redraw()

func _draw() -> void:
	var center := Vector2(size.x*.5,60)
	var urgent := remaining <= 10
	var accent := Sports.CORAL if urgent else Color("35c6bb")
	draw_circle(center+Vector2.DOWN*3,36,INK,true,-1,true)
	draw_rect(Rect2(center-Vector2(6,42),Vector2(12,9)),INK)
	draw_circle(center,36,CREAM,true,-1,true)
	draw_arc(center,30,0,TAU,80,Color("eadcc9"),5,true)
	if fraction > 0:
		draw_arc(center,30,-PI*.5,TAU*fraction-PI*.5,80,accent,5,true)
	var seconds := ceili(remaining) if remaining > 0 else floori(-remaining)
	var stamp := tr("%d:%02d") % [seconds/60, seconds%60]
	if remaining <= 0:
		stamp = tr("+%s") % stamp
	lettering(center,stamp,19 if stamp.length() <= 4 else 15,INK)
	if announce_start:
		draw_countdown()
