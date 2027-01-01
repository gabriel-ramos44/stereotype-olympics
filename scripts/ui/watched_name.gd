extends Control
## Name of whoever the camera follows, on a slanted strip in the player's colour.
const Ink = preload("res://scripts/ui/hud_ink.gd")
const Points = preload("res://scripts/ui/match_points.gd")
const FONT_SIZE := 28
const NAME_WIDTH := 300.0
const HEIGHT := 46.0
const PADDING := 28.0
const LEAN := 10.0
const BOTTOM := 32.0
var label := ""
var seat := 0

func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

## Without a name, nothing is shown.
func present(text: String, player_seat := 0) -> void:
	label = text
	seat = player_seat
	queue_redraw()

func slanted(area: Rect2, color: Color) -> void:
	var start := area.position
	var end := area.end
	draw_colored_polygon(PackedVector2Array([Vector2(start.x+LEAN,start.y),Vector2(end.x+LEAN,start.y),end,Vector2(start.x,end.y)]),color)

func _draw() -> void:
	if label.is_empty():
		return
	var text := Points.fit(label,FONT_SIZE,NAME_WIDTH)
	var wide := Points.width(text[0],text[1])
	var strip := Rect2((size.x-wide-LEAN)*0.5-PADDING,size.y-BOTTOM-HEIGHT,wide+PADDING*2,HEIGHT)
	slanted(Rect2(strip.position+Vector2(0,4),strip.size),Color(Ink.INK,0.9))
	slanted(strip,(Points.COLORS[seat] as Color).darkened(0.16))
	draw_string(Points.Sports.DISPLAY,Vector2((size.x-wide)*0.5,strip.get_center().y+text[1]*0.35),text[0],HORIZONTAL_ALIGNMENT_LEFT,-1,text[1],Ink.CREAM)
