extends "res://scripts/ui/sports_countdown.gd"
## Remaining time in outlined numbers. The last seconds turn coral and beat.
const Ink = preload("res://scripts/ui/hud_ink.gd")
const FONT_SIZE := 40
const CENTER_Y := 46.0
const URGENT := 10.0
## Negative until the match sends the first time.
var remaining := -1.0
var announce_start := true

func refresh(countdown: float, seconds: float, duration: int) -> void:
	var counting := beat > 0 or phase < .55
	update_countdown(countdown,duration-seconds)
	var next := maxf(0.0,seconds)
	var changed := ceili(next) != ceili(remaining) or remaining < 0.0
	remaining = next
	if changed or remaining <= URGENT or (announce_start and (counting or beat > 0)):
		queue_redraw()

func _draw() -> void:
	if remaining >= 0.0:
		var seconds := ceili(remaining)
		var urgent := remaining <= URGENT
		var pulse := 1.0+.16*pow(fposmod(remaining,1.0),4) if urgent else 1.0
		draw_set_transform(Vector2(size.x*.5,CENTER_Y),0,Vector2.ONE*pulse)
		Ink.letters(self,Vector2(0,FONT_SIZE*.35),tr("%d:%02d") % [seconds/60, seconds%60],FONT_SIZE,Sports.CORAL if urgent else CREAM,.5,16)
		draw_set_transform(Vector2.ZERO)
	if announce_start:
		draw_countdown()
