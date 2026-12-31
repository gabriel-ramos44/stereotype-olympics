extends Control
## Championship ranking on the pause panel. Totals count up and the players move to their new places.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const Sidebar = preload("res://scripts/ui/match_sidebar.gd")
const Points = preload("res://scripts/ui/match_points.gd")
const COLORS = preload("res://scripts/minigames/japan_subway/subway_ticket.gd").RINGS
const CREAM := Sports.FESTIVAL_CREAM
const TEAL := Color("35c6bb")
const YELLOW := Color("ffd35a")
const TOP := 640.0
const BOTTOM := 510.0
const LEFT := 54.0
const TITLE_WIDTH := 470.0
const NAME_WIDTH := 178.0
const ROWS_Y := 178.0
const STEP := 82.0
const SLIDE_TIME := 0.3
const COUNT_AT := 0.8
const COUNT_TIME := 0.7
const MOVE_AT := 1.6
const MOVE_TIME := 0.55
const TOTAL_TIME := MOVE_AT+MOVE_TIME

## Best first: "place", "name", "seat", "gained" and "total".
var rows: Array = []
## Row where each player starts, by index in rows.
var before: Array = []
var caption := ""
var title := ""
var final := false
var clock := 0.0

func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func present(entries: Array, played: int, matches: int) -> void:
	rows = entries
	final = played >= matches
	caption = tr("Match %d of %d") % [played,matches]
	title = tr("Ranking")
	if final:
		var champions := rows.filter(func(row: Dictionary): return row.place == 1).map(func(row: Dictionary): return row.name)
		caption = tr("Champion") if champions.size() == 1 else tr("Champions")
		title = " & ".join(champions)
	var order := range(rows.size())
	order.sort_custom(func(a: int, b: int):
		var first: int = rows[a].total-rows[a].gained
		var second: int = rows[b].total-rows[b].gained
		return first > second if first != second else a < b)
	before = range(rows.size()).map(func(i: int): return order.find(i))
	create_tween().tween_method(advance,0.0,TOTAL_TIME,TOTAL_TIME)

func dismiss() -> Tween:
	var motion := create_tween()
	motion.tween_method(func(amount: float): position.x = -amount*(TOP+Sidebar.STRIPE*3),0.0,1.0,SLIDE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	motion.tween_callback(queue_free)
	return motion

func advance(time: float) -> void:
	clock = time
	position.x = -pow(1.0-clampf(time/SLIDE_TIME,0.0,1.0),3)*(TOP+Sidebar.STRIPE*3)
	queue_redraw()

func write(at: Vector2, text: String, font_size: int, color: Color, align := 0.0, room := 0.0) -> void:
	if room > 0.0:
		var label := Points.fit(text,font_size,room)
		text = label[0]
		font_size = label[1]
	at.x -= Points.width(text,font_size)*align
	draw_string(Sports.DISPLAY,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(TOP,0),Vector2(BOTTOM,size.y),Vector2(0,size.y)]),Color(Sports.FESTIVAL_INK,0.95))
	for i in Sidebar.STRIPES.size():
		var x: float = i*Sidebar.STRIPE
		draw_colored_polygon(PackedVector2Array([Vector2(TOP+x,0),Vector2(TOP+x+Sidebar.STRIPE,0),Vector2(BOTTOM+x+Sidebar.STRIPE,size.y),Vector2(BOTTOM+x,size.y)]),Sidebar.STRIPES[i])
		draw_line(Vector2(TOP+x+Sidebar.STRIPE,0),Vector2(BOTTOM+x+Sidebar.STRIPE,size.y),Sidebar.STRIPES[i],1.5,true)
	write(Vector2(LEFT+2,74),caption,24,TEAL)
	write(Vector2(LEFT-2,140),title,72,YELLOW if final else CREAM,0.0,TITLE_WIDTH)
	var counted := smoothstep(COUNT_AT,COUNT_AT+COUNT_TIME,clock)
	var moved := smoothstep(MOVE_AT,MOVE_AT+MOVE_TIME,clock)
	for i in rows.size():
		var row: Dictionary = rows[i]
		var y: float = ROWS_Y+lerpf(before[i],i,moved)*STEP
		var ink := YELLOW if row.place == 1 and moved == 1.0 else CREAM
		draw_colored_polygon(PackedVector2Array([Vector2(62,y),Vector2(72,y),Vector2(62,y+60),Vector2(52,y+60)]),COLORS[row.seat])
		write(Vector2(96,y+44),str(row.place if moved > 0.5 else int(before[i])+1),40,ink,0.5)
		write(Vector2(130,y+44),row.name,38,CREAM,0.0,NAME_WIDTH)
		write(Vector2(382,y+42),tr("+%d") % row.gained,26,TEAL,1.0)
		write(Vector2(478,y+46),str(roundi(row.total-row.gained*(1.0-counted))),46,ink,1.0)
