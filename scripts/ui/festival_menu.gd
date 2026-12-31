extends Control

signal room_requested(create: bool)
signal practice_requested(index: int)

const Sports = preload("res://scripts/ui/sports_theme.gd")
const LOGO = preload("res://assets/festival_logo.png")
const List = preload("res://scripts/ui/festival_list.gd")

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

func setup(names: Array, player_name: String, endpoint: String, room_code: String) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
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
	status.add_theme_color_override("font_color",List.SELECTED)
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
