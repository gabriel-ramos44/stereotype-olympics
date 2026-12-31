extends Control
## Text choices marked by one coral strip and a cream pointer.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const INK = Sports.FESTIVAL_INK
const CREAM = Sports.FESTIVAL_CREAM
const SELECTED := Color("c73528")
const STEP := 68

var buttons: Array[Button] = []
var sound := AudioStreamPlayer.new()
var clear := StyleBoxEmpty.new()
var selected := Sports.festival_panel(SELECTED, 5)
var marked: Button
## Unmarked text. Over a match it is light, with an outline when nothing is behind it.
var ink := INK
var outline := 0
var silent := false

func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	sound.volume_db = -14
	sound.stream = preload("res://assets/kenney_interface-sounds/Audio/select_001.ogg")
	add_child(sound)

func build(entries: Array, font_size: int, horizontal := false) -> Array[Button]:
	selected.set_content_margin_all(0)
	selected.shadow_size = 2
	var pressed := selected.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("a52e22")
	for style in [clear,selected,pressed]:
		style.content_margin_left = 58
		style.content_margin_right = 24
	var at := Vector2.ZERO
	for entry in entries:
		var item := Button.new()
		add_child(item)
		item.position = at
		item.text = entry
		item.add_theme_font_override("font", Sports.DISPLAY)
		item.add_theme_font_size_override("font_size", font_size)
		for state in ["normal","hover","focus","pressed","hover_pressed"]:
			item.add_theme_stylebox_override(state, pressed if state.contains("pressed") else clear)
		item.add_theme_color_override("font_pressed_color",CREAM)
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for key in ["font_color","font_hover_color"]:
			item.add_theme_color_override(key,ink)
		item.add_theme_color_override("font_outline_color",INK)
		item.add_theme_constant_override("outline_size",outline)
		item.size = Vector2(item.get_combined_minimum_size().x,64)
		item.mouse_entered.connect(item.grab_focus)
		item.focus_entered.connect(highlight.bind(item,true))
		item.focus_exited.connect(highlight.bind(item,false))
		item.draw.connect(draw_pointer.bind(item))
		buttons.append(item)
		at += Vector2(item.size.x,0) if horizontal else Vector2(0,STEP)
	for i in buttons.size():
		var previous := buttons[i].get_path_to(buttons[i-1])
		var next := buttons[i].get_path_to(buttons[(i+1)%buttons.size()])
		if horizontal:
			buttons[i].focus_neighbor_left = previous
			buttons[i].focus_neighbor_right = next
		else:
			buttons[i].focus_neighbor_top = previous
			buttons[i].focus_neighbor_bottom = next
	return buttons

## Area covered by the choices, in the parent's space.
func bounds() -> Rect2:
	var area := Rect2(buttons[0].position,buttons[0].size)
	for item in buttons:
		area = area.merge(Rect2(item.position,item.size))
	area.position += position
	return area

## Soft glow that separates the choices from the scene.
static func wash(area: Rect2) -> TextureRect:
	var glow := TextureRect.new()
	var fade := GradientTexture2D.new()
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5,0.5)
	fade.fill_to = Vector2(1,0.5)
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0.0,0.54,1.0])
	fade.gradient.colors = PackedColorArray([Color("fff4d89a"),Color("fff4d883"),Color("fff4d800")])
	glow.texture = fade
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.size = area.size + Vector2(290,165)
	glow.position = area.get_center()-glow.size*0.5
	return glow

## A text field can keep its main action marked, quietly, while it holds the focus.
func highlight(item: Button, on: bool, quiet := false) -> void:
	if on and marked and marked != item:
		highlight(marked,false)
	marked = item if on else null
	var style: StyleBox = selected if on else clear
	var color := CREAM if on else ink
	item.add_theme_constant_override("outline_size",0 if on else outline)
	if on and not quiet and is_node_ready():
		if not silent:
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
	if item == marked:
		var y := item.size.y/2
		item.draw_colored_polygon(PackedVector2Array([Vector2(20,y-14),Vector2(44,y),Vector2(20,y+14)]),CREAM)
