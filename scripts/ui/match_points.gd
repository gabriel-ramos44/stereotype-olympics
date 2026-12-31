extends Control
## Points earned in a minigame: one slanted strip per player, in the player's colour.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const COLORS = preload("res://scripts/minigames/japan_subway/subway_ticket.gd").RINGS
const INK := Sports.FESTIVAL_INK
const CREAM := Sports.FESTIVAL_CREAM
const YELLOW := Color("ffd35a")
const PLACES := ["1st", "2nd", "3rd", "4th", "5th", "6th"]
const STRIP := Vector2(740, 64)
const STEP := 78.0
const BADGE := 104.0
const LEAN := 16.0
## The local player's strip is wider.
const OWN := 26.0
const NAME_WIDTH := 290.0
const DELAY := 0.11
const SLIDE := 0.28

## Best first: "place", "name", "seat", "detail" and "points".
var rows: Array = []
var own_seat := -1
var clock := 0.0

func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func present(entries: Array, seat: int) -> void:
	rows = entries
	own_seat = seat
	var length := rows.size()*DELAY+SLIDE
	create_tween().tween_method(advance,0.0,length,length)

func advance(time: float) -> void:
	clock = time
	queue_redraw()

static func width(text: String, font_size: int) -> float:
	return Sports.DISPLAY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x

## Long names shrink a little, then trim.
static func fit(text: String, font_size: int, room: float) -> Array:
	var smallest := roundi(font_size*0.68)
	if width(text,smallest) > room:
		while text.length() > 1 and width(text+"…",smallest) > room:
			text = text.left(-1)
		text += "…"
	return [text,clampi(floori(font_size*room/maxf(1.0,width(text,font_size))),smallest,font_size)]

## Align goes from 0 at the left to 1 at the right.
func write(at: Vector2, text: String, font_size: int, color: Color, align := 0.0) -> void:
	draw_string(Sports.DISPLAY,at-Vector2(width(text,font_size)*align,0),text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func slanted(area: Rect2, color: Color) -> void:
	var start := area.position
	var end := area.end
	draw_colored_polygon(PackedVector2Array([Vector2(start.x+LEAN,start.y),Vector2(end.x+LEAN,start.y),end,Vector2(start.x,end.y)]),color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(INK,0.45*smoothstep(0.0,0.25,clock)))
	var top := (size.y-rows.size()*STEP-86)*0.5
	var title := tr("RESULTS")
	var at := Vector2((size.x-width(title,84))*0.5,top+58)
	draw_string_outline(Sports.DISPLAY,at+Vector2(0,4),title,HORIZONTAL_ALIGNMENT_LEFT,-1,84,22,INK)
	draw_string(Sports.DISPLAY,at,title,HORIZONTAL_ALIGNMENT_LEFT,-1,84,CREAM)
	# The winner comes in last.
	for i in rows.size():
		var t := clampf((clock-(rows.size()-1-i)*DELAY)/SLIDE,0.0,1.0)
		if t > 0.0:
			draw_strip(rows[i],top+100+i*STEP,(pow(1.0-t,3))*-size.x)

func draw_strip(row: Dictionary, y: float, shift: float) -> void:
	var grow := OWN if row.seat == own_seat else 0.0
	var left := (size.x-STRIP.x-LEAN)*0.5+shift-grow
	var right := left+STRIP.x+grow*2
	slanted(Rect2(left,y+5,right-left,STRIP.y),Color(INK,0.9))
	slanted(Rect2(left,y,right-left,STRIP.y),(COLORS[row.seat] as Color).darkened(0.16))
	slanted(Rect2(left,y,BADGE,STRIP.y),INK)
	# Without any points there is no first place.
	var scored: bool = row.place > 1 or row.points > 0
	write(Vector2(left+(BADGE+LEAN)*0.5,y+43),tr(PLACES[row.place-1]).to_upper() if scored else "–",30,YELLOW if row.place == 1 and scored else CREAM,0.5)
	var label := fit(row.name,36,NAME_WIDTH)
	write(Vector2(left+142,y+45),label[0],label[1],CREAM)
	write(Vector2(right-170,y+42),row.detail,26,CREAM,1.0)
	write(Vector2(right-25,y+47),tr("+%d") % row.points,42,CREAM,1.0)
