extends Control
## Result lettering over the final scene, in the style of the countdown.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const List = preload("res://scripts/ui/festival_list.gd")
const INK := Sports.FESTIVAL_INK
const CREAM := Sports.FESTIVAL_CREAM
const YELLOW := Color("ffd35a")
const CONFETTI := [YELLOW, Sports.FESTIVAL_CORAL, Color("35c6bb")]
const TITLE_SIZE := 128
const TITLE_WIDTH := 1120.0
const TITLE_Y := 118.0
const ACTIONS_Y := 618.0
const LETTER_DELAY := 0.045
const LETTER_TIME := 0.30
const PARTY_TIME := 0.9
## The choices wait, so the last presses of the match do not trigger them.
const ACTIONS_AT := 0.65
## A smaller, brief title while the match goes on, below the clock.
const CALLOUT_SIZE := 92
const CALLOUT_Y := 178.0
const CALLOUT_TIME := 1.8

var title := ""
var note := ""
## Extra line that belongs to the room, such as waiting for the host.
var status := ""
var won := false
var callout := false
var list: List
var sounds := false
var focus_choice := true
var clock := 0.0
var motion: Tween

func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

## Each action is [text, callable]. Without focus, a choice needs the mouse or Tab.
func set_actions(actions: Array, focus := true) -> void:
	focus_choice = focus
	if list:
		list.queue_free()
	list = List.new()
	list.ink = CREAM
	list.outline = 12
	list.silent = true
	list.hide()
	add_child(list)
	var buttons := list.build(actions.map(func(action): return action[0]),32,true)
	for i in buttons.size():
		buttons[i].pressed.connect(actions[i][1])
	list.set_anchors_preset(PRESET_CENTER_TOP)
	list.position = Vector2(size.x*0.5-list.bounds().size.x*0.5,ACTIONS_Y)

func present(text: String, victory: bool, detail := "") -> void:
	dismiss()
	title = text
	won = victory
	note = detail
	show()
	advance(0.0)
	var length := maxf(PARTY_TIME,title.length()*LETTER_DELAY+LETTER_TIME)
	motion = create_tween()
	motion.tween_method(advance,0.0,length,length)
	motion.parallel().tween_callback(offer).set_delay(ACTIONS_AT)

func announce(text: String, victory: bool) -> void:
	dismiss()
	title = text
	won = victory
	callout = true
	show()
	advance(0.0)
	motion = create_tween()
	motion.tween_method(advance,0.0,CALLOUT_TIME,CALLOUT_TIME)
	motion.tween_property(self,"modulate:a",0.0,0.2)
	motion.tween_callback(dismiss)

func dismiss() -> void:
	callout = false
	modulate.a = 1.0
	if motion:
		motion.kill()
	list.hide()
	hide()

func offer() -> void:
	list.position.x = (size.x-list.bounds().size.x)*0.5
	list.show()
	list.modulate.a = 0.0
	list.create_tween().tween_property(list,"modulate:a",1.0,0.15)
	list.silent = true
	if focus_choice:
		list.buttons[0].grab_focus()
	list.silent = not sounds

func advance(time: float) -> void:
	clock = time
	queue_redraw()

func width(text: String, font_size: int) -> float:
	return Sports.DISPLAY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x

func shade(from: float, to: float, color: Color) -> void:
	var clear := Color(color,0)
	draw_polygon(PackedVector2Array([Vector2(0,from),Vector2(size.x,from),Vector2(size.x,to),Vector2(0,to)]),PackedColorArray([color,color,clear,clear]))

func _draw() -> void:
	if callout:
		draw_title(CALLOUT_SIZE,CALLOUT_Y)
		return
	var fade := smoothstep(0.0,0.3,clock)
	shade(0,270,Color(INK,0.42*fade))
	shade(size.y,size.y-270,Color(INK,0.68*fade))
	if won:
		draw_confetti()
	draw_title(TITLE_SIZE,TITLE_Y)
	var lines := note.split("\n",false)
	if not status.is_empty():
		lines.append(status)
	for i in lines.size():
		var at := Vector2((size.x-width(lines[i],28))*0.5,ACTIONS_Y-20-(lines.size()-1-i)*36)
		draw_string_outline(Sports.DISPLAY,at,lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,28,12,Color(INK,fade))
		draw_string(Sports.DISPLAY,at,lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,28,Color(CREAM,fade))

# Every letter pops in turn and leans along a shallow arc.
func draw_title(font_size: int, at_y: float) -> void:
	while width(title,font_size) > TITLE_WIDTH:
		font_size -= 4
	var half := width(title,font_size)*0.5
	for fill in [false,true]:
		var x := size.x*0.5-half
		for i in title.length():
			var step := width(title[i],font_size)
			var t := clampf((clock-i*LETTER_DELAY)/LETTER_TIME,0.0,1.0)
			var bend := (x+step*0.5-size.x*0.5)/maxf(1.0,half)
			if t > 0.0:
				# Overshoot, then settle.
				var pop := 1.0+2.4*pow(t-1.0,3)+1.4*pow(t-1.0,2)
				draw_set_transform(Vector2(x+step*0.5,at_y+16*bend*bend),bend*0.07,Vector2.ONE*maxf(0.01,pop))
				var base := Vector2(-step*0.5,font_size*0.35)
				if fill:
					draw_string(Sports.DISPLAY,base,title[i],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,YELLOW if won else CREAM)
				else:
					draw_string_outline(Sports.DISPLAY,base+Vector2(0,5),title[i],HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,24,INK)
			x += step
	draw_set_transform(Vector2.ZERO)

func draw_confetti() -> void:
	var t := clampf(clock/PARTY_TIME,0.0,1.0)
	var spread := 1.0-pow(1.0-t,3)
	var half := minf(width(title,TITLE_SIZE),TITLE_WIDTH)*0.5
	var scatter := RandomNumberGenerator.new()
	scatter.seed = 11
	for i in 30:
		var direction := -1.0 if i%2 else 1.0
		var goal := Vector2(direction*(half+scatter.randf_range(45,235)),scatter.randf_range(-92,125))
		var at := Vector2(size.x*0.5,TITLE_Y)+goal*Vector2(lerpf(0.55,1.0,spread),spread)+Vector2(0,14*t*t)
		draw_set_transform(at,scatter.randf()*TAU+direction*spread*2.6,Vector2.ONE*smoothstep(0.0,0.25,t))
		draw_rect(Rect2(-11,-6,22,12),INK)
		draw_rect(Rect2(-8,-3,16,6),CONFETTI[scatter.randi()%3])
	draw_set_transform(Vector2.ZERO)
