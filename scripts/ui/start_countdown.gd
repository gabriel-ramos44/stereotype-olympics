extends "res://scripts/ui/sports_countdown.gd"
## 3, 2, 1, GO! for the games whose rules have no countdown of their own.
signal finished
const SECONDS := 3.0
var left := 0.0
var elapsed := 0.0

func _ready() -> void:
	super()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	cancel()

func begin() -> void:
	left = SECONDS
	elapsed = 0.0
	beat = -1
	show()
	set_process(true)

func cancel() -> void:
	left = 0.0
	hide()
	set_process(false)

func _process(delta: float) -> void:
	var counting := left > 0.0
	left = maxf(0.0,left-delta)
	if not counting:
		elapsed += delta
	update_countdown(left,elapsed)
	queue_redraw()
	if counting and left == 0.0:
		finished.emit()
	elif elapsed > 0.6:
		cancel()

func _draw() -> void:
	draw_countdown()
