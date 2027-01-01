extends Control
## Instructions before a match: goal, controls, points and Ready. Online, it also shows who is ready.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const Ink = preload("res://scripts/ui/hud_ink.gd")
const List = preload("res://scripts/ui/festival_list.gd")
const Sidebar = preload("res://scripts/ui/match_sidebar.gd")
const Points = preload("res://scripts/ui/match_points.gd")
const Countdown = preload("res://scripts/ui/start_countdown.gd")
const KEYS := "res://assets/kenney_input-prompts_1.5/Keyboard & Mouse/Double/%s.png"
## Made by tools/bake_briefings.gd. Without them, the match itself stays in view.
const PICTURES := "res://assets/ui/briefings/%d.res"
const LAYER := 22
const TOP := 640.0
const BOTTOM := 520.0
const STRIPE := 14.0
const LEFT := 56.0
const SLIDE_TIME := 0.22
## The panel crosses the whole screen, then draws back to its side.
const COVER_TIME := 0.38
const SETTLE_TIME := 0.5
const LEAVE_TIME := 0.5
const SLANT := TOP-BOTTOM
const FOCUS_GREEN := Color("6ee08a")
const WAITING := Color("46566c")
## By game. These wait for the screen's own countdown.
const COUNTED := [4, 5]
## In the order of the room's games. Each control is an icon and a label; each point, a value and its reason.
const GAMES := [
	{"title": "Candid Commute", "goal": "Photograph the passenger. Don't get caught!",
		"controls": [["mouse_left", "Hold to focus"], ["focus", "Release on green"]],
		"points": [["+1", "per photo"], ["+2", "never caught"]],
		"tip": "Lower your phone before they look up."},
	{"title": "Shit War", "goal": "Hit the others. Most points wins.",
		"controls": [["wasd", "Move"], ["mouse_move", "Aim"], ["keyboard_space", "Jump"], ["keyboard_shift", "Run"], ["mouse_left", "Hold to throw"], ["qe", "Dodge"]],
		"points": [["+1", "per heart taken"], ["+1", "per knockout"], ["+2", "last one alive"]],
		"tip": "Hold longer to throw farther."},
	{"title": "Kangaroo Outback", "goal": "Race to the far end and back to the start.",
		"controls": [["wasd", "Move"], ["mouse_move", "Steer"], ["keyboard_space", "Hold to keep hopping"]],
		"points": [["1ST", "wins the race"], ["3:00", "time limit"]],
		"tip": "A fall takes you to the last checkpoint."},
	{"title": "Kangaroo Circuit", "goal": "Race to the far end and back to the start.",
		"controls": [["wasd", "Move"], ["mouse_move", "Steer"], ["keyboard_space", "Hold to keep hopping"]],
		"points": [["1ST", "wins the race"], ["6:00", "time limit"]],
		"tip": "On the way back, rings boost your jump."},
	{"title": "Street Crossing", "goal": "Reach the far sidewalk before the others.",
		"controls": [["wasd", "Move"], ["keyboard_shift", "Run"], ["keyboard_space", "Jump"], ["mouse_left", "Push"], ["mouse_right", "Hold to grab"]],
		"points": [["1ST", "wins the race"], ["3:00", "time limit"]],
		"tip": "Cars and bikes change lanes. Look both ways."},
	{"title": "Knife Step", "goal": "Knock the others out. Most points wins.",
		"controls": [["wasd", "Move"], ["mouse_move", "Look"], ["keyboard_space", "Jump"], ["keyboard_shift", "Dash"], ["mouse_left", "Quick cut"], ["mouse_right", "Heavy cut"]],
		"points": [["+1", "per HP taken"], ["+2", "per knockout"], ["+3", "last one alive"]],
		"tip": "Hits from behind deal 1 extra damage."},
]

## Online: the player pressed or took back Ready.
signal ready_changed(value: bool)
## Offline: the match can begin.
signal started
## The sweep hides everything behind the panel, and later stops at its side.
signal covered
signal settled

## The menu asks for the screen in the games that begin by themselves.
static var pending := false
var online := false
var game := 0
## Online, one row per player: "name", "seat" and "ready".
var players: Array = []
var own_seat := -1
var body := Control.new()
var side := Control.new()
## Text and choices of the panel.
var words := Control.new()
var opened := false
## Online, Ready waits for the map.
var loading := false
var revealed := true
## How far the edge of the panel is from its place.
var reach := 0.0
var motion: Tween
var list: List
var button: Button
var countdown := Countdown.new()
var picture: Texture2D
var icons := {}

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(body)
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	body.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	body.draw.connect(draw_body)
	body.hide()
	body.add_child(side)
	side.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	side.mouse_filter = MOUSE_FILTER_IGNORE
	side.draw.connect(draw_side)
	side.add_child(words)
	words.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	words.mouse_filter = MOUSE_FILTER_IGNORE
	words.draw.connect(draw_words)
	add_child(countdown)
	set_process_unhandled_key_input(false)

## Practice of a game that waits for a start.
static func attach(arena: Node, id: int) -> Control:
	pending = false
	var layer := CanvasLayer.new()
	layer.layer = LAYER
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	arena.add_child(layer)
	var screen := new()
	layer.add_child(screen)
	screen.open(id)
	return screen

## Practice of a game that begins by itself. Only when it is opened from the menu, not on a replay.
static func offer(arena: Node, id: int) -> void:
	if not pending or arena.has_meta("online"):
		return
	var screen := attach(arena,id)
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	screen.started.connect(func():
		arena.process_mode = Node.PROCESS_MODE_INHERIT
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)

## With a sweep, the panel first covers whatever is on screen.
func open(id: int, sweep := false) -> void:
	game = id
	opened = true
	if ResourceLoader.exists(PICTURES % game):
		picture = load(PICTURES % game)
	for control in GAMES[game].controls:
		for key in keys_of(control[0]):
			icons[key] = load(KEYS % key)
	list = List.new()
	list.ink = Ink.CREAM
	list.silent = true
	words.add_child(list)
	list.position = Vector2(LEFT-16,600)
	button = list.build([tr("Ready")],36)[0]
	button.pressed.connect(press)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	body.show()
	focus()
	list.silent = false
	set_process_unhandled_key_input(not online)
	motion = create_tween()
	if not sweep:
		motion.tween_method(slide,0.0,1.0,SLIDE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		return
	revealed = false
	words.modulate.a = 0.0
	stretch(-TOP-STRIPE*3)
	motion.tween_method(stretch,reach,size.x-BOTTOM,COVER_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	motion.tween_callback(func():
		revealed = true
		body.queue_redraw()
		covered.emit())
	motion.tween_method(stretch,size.x-BOTTOM,0.0,SETTLE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	motion.parallel().tween_property(words,"modulate:a",1.0,0.2).set_delay(SETTLE_TIME-0.2)
	motion.tween_callback(settled.emit)

func is_open() -> bool:
	return opened

func focus() -> void:
	if opened and not loading and side.visible:
		button.grab_focus()

func set_loading(value: bool) -> void:
	loading = value
	allow(not value)
	button.modulate.a = 0.6 if value else 1.0
	name_button()
	focus()

func allow(value: bool) -> void:
	button.focus_mode = FOCUS_ALL if value else FOCUS_NONE
	button.mouse_filter = MOUSE_FILTER_STOP if value else MOUSE_FILTER_IGNORE

func name_button() -> void:
	button.text = tr("Loading...") if loading else tr("Not Ready") if is_ready(own_seat) else tr("Ready")
	button.size.x = button.get_combined_minimum_size().x
	words.queue_redraw()

## A match that begins on its own, such as a restart, also ends the countdown.
func close() -> void:
	leave()
	if countdown.left > 0.0:
		countdown.cancel()

## The panel crosses the screen and the match appears behind it. Nothing waits for this.
func leave() -> void:
	if not opened:
		return
	opened = false
	set_process_unhandled_key_input(false)
	allow(false)
	body.mouse_filter = MOUSE_FILTER_IGNORE
	side.show()
	motion.kill()
	revealed = true
	words.modulate.a = 1.0
	stretch(0.0)
	motion = create_tween()
	motion.tween_method(cross,0.0,size.x+SLANT,LEAVE_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	motion.parallel().tween_property(words,"modulate:a",0.0,0.15) # The countdown passes over the panel.
	motion.tween_callback(func():
		body.hide()
		picture = null)

func press() -> void:
	if not opened or loading:
		return
	if online:
		ready_changed.emit(not is_ready(own_seat))
		return
	leave()
	if game not in COUNTED:
		close()
		started.emit()
		return
	countdown.finished.connect(func():
		close()
		started.emit(),CONNECT_ONE_SHOT)
	countdown.begin()

func is_ready(seat: int) -> bool:
	return players.any(func(player: Dictionary): return player.seat == seat and player.ready)

## Names by seat, and the seats already marked as ready.
func set_players(names: Dictionary, marked: Array, seat: int) -> void:
	own_seat = seat
	players.clear()
	var seats := names.keys()
	seats.sort()
	for place in seats:
		players.append({"seat": place, "name": names[place], "ready": place in marked})
	name_button()
	body.queue_redraw()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_open():
		Sports.open_main_menu(self)
	get_viewport().set_input_as_handled()

func slide(amount: float) -> void:
	side.position.x = (amount-1.0)*(TOP+STRIPE*3)

func stretch(amount: float) -> void:
	reach = amount
	side.queue_redraw()

func cross(x: float) -> void:
	side.position.x = x
	body.queue_redraw()

static func keys_of(id: String) -> Array:
	match id:
		"wasd":
			return ["keyboard_w","keyboard_a","keyboard_s","keyboard_d"]
		"qe":
			return ["keyboard_q","keyboard_e"]
		"focus":
			return []
	return [id]

func draw_body() -> void:
	if not revealed:
		return
	# While leaving, only the part ahead of the panel is still covered.
	var edge := side.position.x+TOP*0.5 if not opened else -SLANT
	var far := body.size.x*2+TOP
	var area := PackedVector2Array([Vector2.ZERO,Vector2(body.size.x,0),body.size,Vector2(0,body.size.y)])
	if not opened:
		var ahead := Geometry2D.intersect_polygons(area,PackedVector2Array([Vector2(edge,0),Vector2(far,0),Vector2(far,body.size.y),Vector2(edge-SLANT,body.size.y)]))
		if ahead.is_empty():
			return
		area = ahead[0]
	if picture:
		var view := picture.get_size()*maxf(body.size.x/picture.get_width(),body.size.y/picture.get_height())
		var corner := (body.size-view)*0.5
		var uvs := PackedVector2Array()
		for point in area:
			uvs.append((point-corner)/view)
		body.draw_colored_polygon(area,Color.WHITE,uvs,picture)
	else:
		body.draw_colored_polygon(area,Color(Ink.INK,1.0 if loading else 0.5))
	for i in players.size():
		var row := Rect2(body.size.x-216,body.size.y-26-(players.size()-i)*43,192,36)
		if row.position.x > edge:
			draw_player(players[i],row)

func draw_player(player: Dictionary, area: Rect2) -> void:
	var color: Color = Points.COLORS[player.seat]
	var style := Sports.festival_panel(color.darkened(0.2) if player.ready else WAITING,18)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0,2)
	if player.seat == own_seat:
		style.border_color = Ink.CREAM
		style.set_border_width_all(3)
	body.draw_style_box(style,area)
	var center := area.position+Vector2(19,18)
	body.draw_circle(center,11,Ink.CREAM if player.ready else color,true,-1,true)
	if player.ready:
		body.draw_polyline(PackedVector2Array([center+Vector2(-5,0),center+Vector2(-1,4),center+Vector2(6,-5)]),Ink.INK,3.5,true)
	var label := Points.fit(player.name,19,136)
	Ink.letters(body,area.position+Vector2(39,25),label[0],label[1],Ink.CREAM,0.0,6)

func write(at: Vector2, text: String, px: int, color := Ink.CREAM) -> void:
	words.draw_string(Sports.DISPLAY,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

## Largest size that fits the slanted edge at this height.
static func fitted(text: String, px: int, y: float, x := LEFT) -> int:
	while Ink.width(text,px) > lerpf(TOP,BOTTOM,y/720.0)-x-14:
		px -= 1
	return px

func draw_icon(id: String, at: Vector2, px: float) -> void:
	words.draw_texture_rect(icons[id],Rect2(at-Vector2.ONE*px*0.5,Vector2.ONE*px),false)

func draw_prompt(id: String, at: Vector2) -> void:
	match id:
		"wasd":
			for key in [["w",0,-1],["a",-1,0],["s",0,0],["d",1,0]]:
				draw_icon("keyboard_"+key[0],at+Vector2(key[1]*23,key[2]*23+11),29)
		"qe":
			draw_icon("keyboard_q",at-Vector2(16,0),38)
			draw_icon("keyboard_e",at+Vector2(16,0),38)
		"focus":
			words.draw_arc(at,18,0,TAU,48,FOCUS_GREEN,5,true)
			words.draw_circle(at,6,FOCUS_GREEN,true,-1,true)
		_:
			draw_icon(id,at,66 if id.begins_with("keyboard") else 58)

func draw_side() -> void:
	var height := side.size.y
	var top := TOP+reach
	var bottom := BOTTOM+reach
	side.draw_colored_polygon(PackedVector2Array([Vector2(minf(0.0,top-1),0),Vector2(top,0),Vector2(bottom,height),Vector2(minf(-SLANT,bottom-1),height)]),Color(Ink.INK,lerpf(0.97,1.0,clampf(absf(reach)/200,0,1))))
	for i in 3:
		var x := i*STRIPE
		side.draw_colored_polygon(PackedVector2Array([Vector2(top+x,0),Vector2(top+x+STRIPE,0),Vector2(bottom+x+STRIPE,height),Vector2(bottom+x,height)]),Sidebar.STRIPES[i])
		side.draw_line(Vector2(top+x+STRIPE,0),Vector2(bottom+x+STRIPE,height),Sidebar.STRIPES[i],1.5,true)

func draw_words() -> void:
	var info: Dictionary = GAMES[game]
	var title := tr(info.title)
	write(Vector2(LEFT-2,104),title,fitted(title,62,104))
	var goal := tr(info.goal)
	write(Vector2(LEFT,146),goal,fitted(goal,22,146))
	for i in info.controls.size():
		var spot := Vector2(LEFT+28+(i%2)*256,212+floori(i/2.0)*74)
		draw_prompt(info.controls[i][0],spot)
		write(spot+Vector2(44,8),tr(info.controls[i][1]),22)
	var y := 286.0+ceili(info.controls.size()/2.0)*54
	for i in info.points.size():
		write(Vector2(LEFT+i*160,y),tr(info.points[i][0]),44,Ink.YELLOW)
		write(Vector2(LEFT+i*160,y+28),tr(info.points[i][1]),18)
	var mark := tr("TIP")
	write(Vector2(LEFT,y+82),mark,19,Ink.TEAL)
	var tip := tr(info.tip)
	var beside := LEFT+Ink.width(mark,19)+12
	write(Vector2(beside,y+82),tip,fitted(tip,19,y+82,beside))
	if not players.is_empty():
		var marked := players.filter(func(player: Dictionary): return player.ready).size()
		write(Vector2(list.position.x+button.size.x+24,641),tr("%d/%d ready") % [marked,players.size()],22)
