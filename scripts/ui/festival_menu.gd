extends Control

signal room_requested(create: bool)
signal practice_requested(index: int)

const Sports = preload("res://scripts/ui/sports_theme.gd")
const LOGO = preload("res://assets/festival_logo.png")
const INK = Sports.FESTIVAL_INK
const CREAM = Sports.FESTIVAL_CREAM
const SELECTED := Color("c73528")

var home := Control.new()
var games := Control.new()
var form := PanelContainer.new()
var nickname := LineEdit.new()
var address := LineEdit.new()
var code := LineEdit.new()
var status := Label.new()
var code_label := Label.new()
var title := Label.new()
var confirm := Button.new()
var back := Button.new()
var choices: Array[Button] = []
var first_game: Button
var creating := false
var busy := false
var sound := AudioStreamPlayer.new()

func setup(names: Array, player_name: String, endpoint: String, room_code: String) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(sound)
	sound.volume_db = -14
	sound.stream = preload("res://assets/kenney_interface-sounds/Audio/select_001.ogg")
	add_child(home)
	add_child(games)
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(24,12)
	logo.size = Vector2(608,290)
	home.add_child(logo)
	choices = menu_list(home, [tr("Create Room"),tr("Join Room"),tr("Offline Practice")], 300, 42)
	choices[0].pressed.connect(open_form.bind(true))
	choices[1].pressed.connect(open_form.bind(false))
	choices[2].pressed.connect(open_practice)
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
	nickname.text = player_name
	address.text = endpoint
	code.text = room_code
	go_home(0)

func menu_list(parent: Control, entries: Array, top: int, font_size: int) -> Array[Button]:
	var buttons: Array[Button] = []
	var clear := StyleBoxEmpty.new()
	var selected := Sports.festival_panel(SELECTED, 5)
	selected.set_content_margin_all(0)
	selected.shadow_size = 2
	var pressed := selected.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("a52e22")
	for style in [clear,selected,pressed]:
		style.content_margin_left = 58
		style.content_margin_right = 24
	for i in entries.size():
		var item := Button.new()
		parent.add_child(item)
		item.position = Vector2(48, top+i*68)
		item.text = entries[i]
		item.add_theme_font_override("font", Sports.DISPLAY)
		item.add_theme_font_size_override("font_size", font_size)
		for state in ["normal","hover","focus","pressed","hover_pressed"]:
			item.add_theme_stylebox_override(state, pressed if state.contains("pressed") else clear)
		item.add_theme_color_override("font_pressed_color",CREAM)
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.add_theme_color_override("font_hover_color",INK)
		item.size = Vector2(item.get_combined_minimum_size().x,64)
		item.mouse_entered.connect(item.grab_focus)
		item.focus_entered.connect(highlight.bind(item,selected,CREAM))
		item.focus_exited.connect(highlight.bind(item,clear,INK))
		item.draw.connect(draw_pointer.bind(item))
		buttons.append(item)
	# Local soft fill follows the visible list, including the practice heading.
	var bounds := Rect2(buttons[0].position,buttons[0].size)
	for item in buttons:
		bounds = bounds.merge(Rect2(item.position,item.size))
	if parent == games:
		bounds = bounds.expand(Vector2(54,76))
	var wash := TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5,0.5)
	fade.fill_to = Vector2(1,0.5)
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0,0.54,1.0])
	fade.gradient.colors = PackedColorArray([Color("fff4d89a"),Color("fff4d883"),Color("fff4d800")])
	wash.texture = fade
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.size = bounds.size + Vector2(290,165)
	wash.position = bounds.get_center()-wash.size*0.5
	parent.add_child(wash)
	parent.move_child(wash,0)
	for i in buttons.size():
		buttons[i].focus_neighbor_top = buttons[i].get_path_to(buttons[i-1])
		buttons[i].focus_neighbor_bottom = buttons[i].get_path_to(buttons[(i+1)%buttons.size()])
	return buttons

func highlight(item: Button, style: StyleBox, color: Color) -> void:
	if color == CREAM and is_node_ready():
		sound.play()
		item.pivot_offset = Vector2(0,32)
		item.scale = Vector2(0.96,0.96)
		item.create_tween().tween_property(item,"scale",Vector2.ONE,0.15).set_trans(Tween.TRANS_QUAD)
	for state in ["normal","hover"]:
		item.add_theme_stylebox_override(state,style)
	for key in ["font_color","font_hover_color","font_focus_color"]:
		item.add_theme_color_override(key,color)
	item.queue_redraw()

func draw_pointer(item: Button) -> void:
	if item.has_focus():
		var y := item.size.y/2
		item.draw_colored_polygon(PackedVector2Array([Vector2(20,y-14),Vector2(44,y),Vector2(20,y+14)]),CREAM)

func build_form() -> void:
	add_child(form)
	form.anchor_top = 0.5
	form.anchor_bottom = 0.5
	form.grow_vertical = GROW_DIRECTION_BOTH
	form.offset_left = 48
	form.offset_right = 508
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation",8)
	form.add_child(stack)
	stack.add_child(Sports.stripes())
	stack.add_child(title)
	Sports.heading(title,36)
	var notice := Label.new()
	notice.text = tr("Private multiplayer playtest")
	stack.add_child(notice)
	var name_label := Label.new()
	name_label.text = tr("Nickname")
	var server_label := Label.new()
	server_label.text = tr("Server address")
	code_label.text = tr("Room code")
	for node in [name_label,nickname,server_label,address,code_label,code,status,confirm,back]:
		stack.add_child(node)
	nickname.max_length = 24
	address.max_length = 128
	code.max_length = 6
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_color_override("font_color",SELECTED)
	back.text = tr("Back")
	back.flat = true
	back.pressed.connect(close_form)
	confirm.pressed.connect(submit)
	for field in [nickname,address,code]:
		field.text_submitted.connect(func(_value: String): submit())

func submit() -> void:
	if not busy:
		room_requested.emit(creating)

func set_busy(value: bool) -> void:
	busy = value
	confirm.disabled = busy
	back.disabled = busy
	for field in [nickname,address,code]:
		field.editable = not busy

func go_home(index: int) -> void:
	games.hide()
	form.hide()
	home.show()
	choices[index].grab_focus()

func open_form(create: bool, message := "") -> void:
	creating = create
	home.hide()
	games.hide()
	form.show()
	title.text = tr("Create Room") if create else tr("Join Room")
	confirm.text = title.text
	code.visible = not create
	code_label.visible = not create
	status.text = message
	status.visible = not message.is_empty()
	nickname.grab_focus()

func open_practice() -> void:
	home.hide()
	games.show()
	first_game.grab_focus()

func close_form() -> void:
	if not busy:
		go_home(0 if creating else 1)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not home.visible:
		if games.visible:
			go_home(2)
		else:
			close_form()
		get_viewport().set_input_as_handled()
