extends Control

signal room_requested(create: bool)
signal practice_requested(index: int)
## Before the form is laid out, so the room can choose how it connects.
signal form_opened
## Back to the room that was interrupted.
signal resume_requested
## Gave up waiting for a match to end.
signal cancelled

const Sports = preload("res://scripts/ui/sports_theme.gd")
const LOGO = preload("res://assets/festival_logo.png")
const List = preload("res://scripts/ui/festival_list.gd")
const Page = preload("res://scripts/ui/settings_page.gd")
const FORM_TOP := 298
const CODE_STEP := 74
const CODE_GAP := 12

var home := Control.new()
var games := Control.new()
var form := Control.new()
var preferences := Control.new()
var page := Page.new()
var logo := TextureRect.new()
var nickname := LineEdit.new()
var address := LineEdit.new()
var code := LineEdit.new()
var status := Label.new()
var code_label: Label
var actions := List.new()
var glow: TextureRect
var confirm: Button
var back: Button
var choices: Array[Button] = []
## Only with an interrupted room.
var resume: Button
var first_game: Button
var creating := false
var busy := false
var waiting := false
var server_label: Label
var hint := ""

func setup(names: Array, player_name: String, endpoint: String, room_code: String, resumable := false) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(home)
	add_child(games)
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(24,12)
	logo.size = Vector2(608,290)
	logo.mouse_filter = MOUSE_FILTER_IGNORE
	var options := [tr("Create Room"),tr("Join Room"),tr("Offline Practice"),tr("Settings"),tr("Quit")]
	if resumable:
		options.push_front(tr("Reconnect"))
	choices = menu_list(home, options, 284 if resumable else 300, 42)
	if resumable:
		resume = choices.pop_front()
		resume.pressed.connect(resume_requested.emit)
	choices[0].pressed.connect(open_form.bind(true))
	choices[1].pressed.connect(open_form.bind(false))
	choices[2].pressed.connect(open_practice)
	choices[3].pressed.connect(open_settings)
	choices[4].pressed.connect(func(): get_tree().quit())
	var heading := Label.new()
	heading.text = tr("Offline Practice")
	Sports.heading(heading, 48)
	heading.position = Vector2(54,76)
	games.add_child(heading)
	var entries := []
	for game in names:
		entries.append(tr(game))
	entries.append(tr("Back"))
	var buttons := menu_list(games, entries, 164, 33)
	first_game = buttons[0]
	for i in names.size():
		buttons[i].pressed.connect(practice_requested.emit.bind(i))
	buttons.back().pressed.connect(go_home.bind(2))
	build_form()
	build_settings()
	add_child(logo) # Above the soft glow of every page.
	nickname.text = player_name
	address.text = endpoint
	code.text = room_code
	go_home(0)
	if resume:
		resume.grab_focus()

func menu_list(parent: Control, entries: Array, top: int, font_size: int) -> Array[Button]:
	var list := List.new()
	list.position = Vector2(48,top)
	parent.add_child(list)
	var buttons := list.build(entries,font_size)
	# Local soft fill follows the visible list, including the practice heading.
	var bounds := list.bounds()
	if parent == games:
		bounds = bounds.expand(Vector2(54,76))
	var wash := List.wash(bounds)
	parent.add_child(wash)
	parent.move_child(wash,0)
	return buttons

func build_settings() -> void:
	add_child(preferences)
	var heading := Label.new()
	heading.text = tr("Settings")
	Sports.heading(heading,48)
	heading.position = Vector2(54,76)
	preferences.add_child(heading)
	page.position = Vector2(48,164)
	preferences.add_child(page)
	page.setup(List.INK,List.SELECTED)
	page.closed.connect(go_home.bind(3))
	var area := page.list.bounds()
	area.position += page.position
	var wash := List.wash(area.expand(Vector2(54,76)))
	preferences.add_child(wash)
	preferences.move_child(wash,0)

func build_form() -> void:
	add_child(form)
	caption(tr("Nickname"),Vector2(54,FORM_TOP))
	form.add_child(nickname)
	nickname.position = Vector2(54,FORM_TOP+24)
	write_in(nickname,42,4)
	nickname.size = Vector2(CODE_STEP*6-CODE_GAP,62)
	nickname.max_length = 24
	code_label = caption(tr("Room Code"),Vector2(54,FORM_TOP+98))
	form.add_child(code)
	code.position = Vector2(54,FORM_TOP+122)
	write_in(code,42,0)
	code.size = nickname.size
	code.max_length = 6
	code.selecting_enabled = false
	# The field only edits; each character is drawn over its own mark.
	for key in ["font_color","font_uneditable_color","caret_color"]:
		code.add_theme_color_override(key,Color.TRANSPARENT)
	code.draw.connect(draw_code)
	code.text_changed.connect(func(value: String):
		var at := code.caret_column
		code.text = value.to_upper()
		code.caret_column = at
		name_confirm(tr("Join Room"))) # No longer the interrupted room.
	form.add_child(actions)
	var buttons := actions.build([tr("Create Room"),tr("Back")],42)
	confirm = buttons[0]
	back = buttons[1]
	confirm.pressed.connect(submit)
	back.pressed.connect(close_form)
	form.add_child(status)
	status.size.x = 560
	status.add_theme_font_override("font",Sports.DISPLAY)
	status.add_theme_font_size_override("font_size",20)
	status.add_theme_color_override("font_color",List.INK)
	server_label = caption(tr("Server"),Vector2(54,676))
	server_label.add_theme_font_size_override("font_size",18)
	form.add_child(address)
	address.position = Vector2(122,674)
	write_in(address,18,2)
	address.size = Vector2(230,32)
	address.max_length = 128
	for field in [nickname,code,address]:
		field.text_submitted.connect(func(_value: String): submit())
		field.gui_input.connect(leave_field.bind(field))
		field.focus_entered.connect(func():
			field.edit.call_deferred()
			actions.highlight(confirm,true,true))

func caption(value: String, at: Vector2) -> Label:
	var item := Label.new()
	item.text = value
	item.position = at
	Sports.heading(item,22)
	form.add_child(item)
	return item

# Large text over a single line, without a box.
func write_in(field: LineEdit, font_size: int, line: int) -> void:
	for state in ["normal","focus","read_only"]:
		var style := StyleBoxFlat.new()
		style.draw_center = false
		style.border_width_bottom = line
		style.border_color = List.SELECTED if state == "focus" else Color(List.INK,0.45)
		field.add_theme_stylebox_override(state,style)
	field.add_theme_font_override("font",Sports.DISPLAY)
	field.add_theme_font_size_override("font_size",font_size)
	field.add_theme_color_override("font_color",List.INK)
	field.add_theme_color_override("font_uneditable_color",List.INK)
	field.add_theme_constant_override("caret_width",3)
	field.keep_editing_on_text_submit = true

func draw_code() -> void:
	var active := mini(code.caret_column,5) if code.has_focus() else -1
	for i in 6:
		var x := i*CODE_STEP
		var width := CODE_STEP-CODE_GAP
		code.draw_rect(Rect2(x,58,width,4),List.SELECTED if i == active else Color(List.INK,0.45))
		if i < code.text.length():
			code.draw_string(Sports.DISPLAY,Vector2(x,47),code.text[i],HORIZONTAL_ALIGNMENT_CENTER,width,42,List.INK)

func leave_field(event: InputEvent, field: LineEdit) -> void:
	for step in [["ui_up",field.focus_neighbor_top],["ui_down",field.focus_neighbor_bottom]]:
		if event.is_action_pressed(step[0],true):
			field.get_node(step[1]).grab_focus()
			field.accept_event()
			return
func submit() -> void:
	if not busy:
		room_requested.emit(creating)

func set_busy(value: bool) -> void:
	busy = value
	actions.modulate.a = 0.55 if busy else 1.0
	for field in [nickname,address,code]:
		field.editable = not busy

## Already accepted by the room. Only Back is available until its match ends.
func wait_turn(message: String) -> void:
	waiting = true
	actions.modulate.a = 1.0
	confirm.modulate.a = 0.55
	status.text = message
	status.show()
	back.grab_focus()

func go_home(index: int) -> void:
	games.hide()
	form.hide()
	preferences.hide()
	logo.show()
	home.show()
	choices[index].grab_focus()

func hide_server() -> void:
	address.hide()
	server_label.hide()

func open_form(create: bool, message := "", again := false) -> void:
	creating = create
	hint = ""
	form_opened.emit()
	if message.is_empty():
		message = hint
	home.hide()
	games.hide()
	form.show()
	logo.show()
	name_confirm(tr("Create Room") if create else tr("Reconnect") if again else tr("Join Room"))
	code.visible = not create
	code_label.visible = not create
	actions.position = Vector2(48,FORM_TOP+(104 if create else 200))
	status.position = Vector2(54,actions.position.y+List.STEP*2+2)
	status.text = message
	status.visible = not message.is_empty()
	if glow:
		glow.queue_free()
	# Reach the captions on the left and the message below the choices.
	glow = List.wash(Rect2(0,FORM_TOP,500,status.position.y+30-FORM_TOP))
	form.add_child(glow)
	form.move_child(glow,0)
	var stops: Array[Control] = [nickname,confirm,back]
	if address.visible:
		stops.append(address)
	if not create:
		stops.insert(1,code)
	for i in stops.size():
		stops[i].focus_neighbor_top = stops[i].get_path_to(stops[i-1])
		stops[i].focus_neighbor_bottom = stops[i].get_path_to(stops[(i+1)%stops.size()])
	for field in [nickname,code]:
		field.caret_column = field.text.length()
	if create or nickname.text.is_empty():
		nickname.grab_focus()
	else:
		code.grab_focus()

func name_confirm(value: String) -> void:
	confirm.text = value
	confirm.size.x = confirm.get_combined_minimum_size().x

func open_practice() -> void:
	logo.hide()
	home.hide()
	games.show()
	first_game.grab_focus()

func open_settings() -> void:
	logo.hide()
	home.hide()
	preferences.show()
	page.open()

func close_form() -> void:
	if waiting:
		cancelled.emit()
	elif not busy:
		go_home(0 if creating else 1)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not home.visible:
		if games.visible:
			go_home(2)
		else:
			close_form()
		get_viewport().set_input_as_handled()
