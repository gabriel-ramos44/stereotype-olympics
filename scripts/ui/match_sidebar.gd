extends Control
## Pause panel. It covers one side of the match and uses the same choices as the main menu.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const List = preload("res://scripts/ui/festival_list.gd")
const TOP := 520.0
const BOTTOM := 390.0
const STRIPE := 16.0
const STRIPES := [Color("35c6bb"), Color("ffd35a"), Sports.FESTIVAL_CORAL]
const LEFT := 54.0
const TITLE_WIDTH := 400.0
const SLIDE_TIME := 0.22

var veil := ColorRect.new()
var side := Control.new()
var title := Label.new()
var help := Label.new()
var list: List
var sounds := false
var slide: Tween

func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	veil.material = ShaderMaterial.new()
	veil.material.shader = preload("res://scripts/ui/match_blur.gdshader")
	for layer in [veil,side]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		layer.mouse_filter = MOUSE_FILTER_IGNORE
	side.draw.connect(draw_side)
	side.add_child(title)
	title.position = Vector2(LEFT,128)
	side.add_child(help)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_theme_font_size_override("font_size",15)
	help.add_theme_color_override("font_color",Color(Sports.FESTIVAL_CREAM,0.82))

## Each action is [text, callable]. Online matches keep running, so they stay sharp.
func setup(heading: String, actions: Array, notes := "", blur := true) -> void:
	veil.visible = blur
	var font_size := 76
	while Sports.DISPLAY.get_string_size(heading,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > TITLE_WIDTH:
		font_size -= 2
	title.text = heading
	Sports.heading(title,font_size)
	title.add_theme_color_override("font_color",Sports.FESTIVAL_CREAM)
	list = List.new()
	list.ink = Sports.FESTIVAL_CREAM
	list.position = Vector2(LEFT-14,272)
	side.add_child(list)
	var buttons := list.build(actions.map(func(action): return action[0]),38)
	for i in buttons.size():
		buttons[i].pressed.connect(actions[i][1])
	help.text = notes
	help.position = Vector2(LEFT+2,list.bounds().end.y+22)
	help.size = Vector2(334,0)

func rename(index: int, text: String) -> void:
	var item := list.buttons[index]
	item.text = text
	item.size.x = item.get_combined_minimum_size().x

func open() -> void:
	if visible:
		return
	show()
	list.silent = true
	list.buttons[0].grab_focus()
	list.silent = not sounds
	move(0.0)
	slide = create_tween()
	slide.tween_method(move,0.0,1.0,SLIDE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func close() -> void:
	if slide:
		slide.kill()
	hide()

func move(amount: float) -> void:
	side.position.x = (amount-1.0)*(TOP+STRIPE*3)
	veil.material.set_shader_parameter("amount",amount)

func draw_side() -> void:
	var height := side.size.y
	side.draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(TOP,0),Vector2(BOTTOM,height),Vector2(0,height)]),Color(Sports.FESTIVAL_INK,0.95))
	for i in STRIPES.size():
		var x := i*STRIPE
		side.draw_colored_polygon(PackedVector2Array([Vector2(TOP+x,0),Vector2(TOP+x+STRIPE,0),Vector2(BOTTOM+x+STRIPE,height),Vector2(BOTTOM+x,height)]),STRIPES[i])
		side.draw_line(Vector2(TOP+x+STRIPE,0),Vector2(BOTTOM+x+STRIPE,height),STRIPES[i],1.5,true)
