extends Control
const Sports = preload("res://scripts/ui/sports_theme.gd")
const INK := Sports.INK
const CREAM := Sports.FESTIVAL_CREAM
const TICK := preload("res://assets/kenney_interface-sounds/Audio/tick_002.ogg")
const START := preload("res://assets/kenney_interface-sounds/Audio/confirmation_002.ogg")
var start_sound: AudioStream = START
var beat := -1
var phase := 0.0
var cue := AudioStreamPlayer.new()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_PAUSABLE
	cue.volume_db = -11
	add_child(cue)

func update_countdown(countdown: float, elapsed: float) -> void:
	var step := ceili(countdown)
	if step != beat:
		if (step > 0 or beat > 0) and DisplayServer.get_name() != "headless":
			cue.stream = TICK if step > 0 else start_sound
			cue.pitch_scale = 1.0 + .08*(3-step) if step > 0 else 1.0
			cue.play()
		beat = step
	phase = step-countdown if step > 0 else elapsed

func lettering(at: Vector2, text: String, px: int, tint: Color, outline := 0) -> void:
	var font := Sports.DISPLAY
	var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var baseline := at+Vector2(-width*.5,px*.35)
	if outline > 0:
		draw_string_outline(font,baseline,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,outline,INK)
	draw_string(font,baseline,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func draw_countdown() -> void:
	if beat <= 0 and phase >= .55:
		return
	var at := size*Vector2(.5,.36)
	var t := phase if beat > 0 else phase/.55
	var scale_factor := 1.0+.28*pow(1.0-minf(1,t*4),2)-.85*smoothstep(.69,1,t)
	draw_set_transform(at,-.06,Vector2.ONE*scale_factor)
	var tint := CREAM if beat > 0 else Color("ffd35a")
	var caption := str(beat) if beat > 0 else tr("GO!")
	for side in [-1,1]:
		for i in [-1,0,1]:
			var axis := Vector2(side,i*.44).normalized()
			var p := axis*(68+t*12 if beat > 0 else 125+t*12)
			draw_line(p,p+axis*15,INK,10,true)
			draw_line(p,p+axis*15,Sports.CORAL if i else Color("ffd35a"),6,true)
	lettering(Vector2.ZERO,caption,102 if beat else 84,tint,12)
