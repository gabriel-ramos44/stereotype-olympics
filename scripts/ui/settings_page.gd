extends Control
## Settings with the same choices as the menus. Left and right change the marked row.
signal closed
const Sports = preload("res://scripts/ui/sports_theme.gd")
const List = preload("res://scripts/ui/festival_list.gd")
const Settings = preload("res://scripts/settings.gd")
const PITCH := 102
const TRACK := Rect2(58,64,250,26)
const FULLSCREEN := 2

var list := List.new()
var sliders: Array[HSlider] = []
var changed := false

func setup(ink: Color, fill: Color, silent := false) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	hide()
	list.ink = ink
	list.silent = silent
	add_child(list)
	var buttons := list.build([tr("Volume"),tr("Mouse Speed"),tr("Fullscreen: Off"),tr("Back")],38)
	buttons[1].position.y = PITCH
	buttons[2].position.y = PITCH*2
	buttons[3].position.y = PITCH*2+List.STEP
	add_slider(0,Vector2(0,100),fill,Settings.set_volume)
	add_slider(1,Settings.SPEED_RANGE*100,fill,Settings.set_mouse_speed)
	buttons[FULLSCREEN].pressed.connect(func():
		changed = true
		Settings.set_fullscreen(not Settings.fullscreen)
		name_fullscreen())
	buttons[3].pressed.connect(close)

func add_slider(row: int, limits: Vector2, fill: Color, apply: Callable) -> void:
	var button := list.buttons[row]
	var slider := HSlider.new()
	add_child(slider)
	slider.min_value = limits.x
	slider.max_value = limits.y
	slider.step = 5
	slider.position = button.position+TRACK.position
	slider.size = TRACK.size
	slider.focus_mode = FOCUS_NONE
	for part in [["slider",Color(list.ink,0.28)],["grabber_area",fill],["grabber_area_highlight",fill]]:
		var bar := StyleBoxFlat.new()
		bar.bg_color = part[1]
		bar.set_corner_radius_all(4)
		bar.content_margin_top = 4
		bar.content_margin_bottom = 4
		slider.add_theme_stylebox_override(part[0],bar)
	for state in ["grabber","grabber_highlight"]:
		slider.add_theme_icon_override(state,knob(list.ink))
	var amount := Label.new()
	add_child(amount)
	Sports.heading(amount,20)
	amount.add_theme_color_override("font_color",list.ink)
	amount.position = slider.position+Vector2(TRACK.size.x+12,-1)
	slider.value_changed.connect(func(value: float):
		changed = true
		amount.text = "%d%%" % roundi(value)
		apply.call(value/100.0))
	slider.mouse_entered.connect(button.grab_focus)
	button.gui_input.connect(func(event: InputEvent):
		for side in [["ui_left",-1],["ui_right",1]]:
			if event.is_action_pressed(side[0],true):
				slider.value += slider.step*side[1]
				button.accept_event())
	sliders.append(slider)

static func knob(color: Color) -> GradientTexture2D:
	var circle := GradientTexture2D.new()
	circle.width = 24
	circle.height = 24
	circle.fill = GradientTexture2D.FILL_RADIAL
	circle.fill_from = Vector2(0.5,0.5)
	circle.fill_to = Vector2(1,0.5)
	circle.gradient = Gradient.new()
	circle.gradient.offsets = PackedFloat32Array([0.84,0.98])
	circle.gradient.colors = PackedColorArray([color,Color(color,0)])
	return circle

func name_fullscreen() -> void:
	var item := list.buttons[FULLSCREEN]
	item.text = tr("Fullscreen: On") if Settings.fullscreen else tr("Fullscreen: Off")
	item.size.x = item.get_combined_minimum_size().x

func open() -> void:
	Settings.open()
	for pair in [[sliders[0],Settings.volume],[sliders[1],Settings.mouse_speed]]:
		pair[0].set_value_no_signal(pair[1]*100.0)
		pair[0].value_changed.emit(pair[0].value)
	name_fullscreen()
	changed = false
	show()
	list.buttons[0].grab_focus()

func keep() -> void:
	if changed:
		changed = false
		Settings.save()

func close() -> void:
	keep()
	hide()
	closed.emit()

func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func _exit_tree() -> void:
	keep()
