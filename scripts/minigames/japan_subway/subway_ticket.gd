extends Control
## Ticket and photo totals in opposite corners of the cutaway carriage.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const RINGS := [Color("ef7469"), Color("63aff4"), Color("58be85"), Color("ffbf39"), Color("b497ef"), Color("f090b9")]
const INK := Sports.INK
const PAPER := Sports.PALE
var ticket := Control.new()
var board := Control.new()
var clock := Label.new()
var actors: Array = []
var mirrored := false
var name_labels: Dictionary[int,Label] = {}
var card_width := 165.0
var visible_slots: Array[int] = []
var progress := 0.0
var urgent := false
var cards := {}
## One card per seat, in the player's colour, and the one for whoever was caught.
var panels: Array[StyleBoxFlat] = []
var caught_panels: Array[StyleBoxFlat] = []
var totals: Array[int] = []

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for item in [self,ticket,board,clock]:
		item.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(ticket)
	add_child(board)
	ticket.add_child(clock)
	clock.add_theme_font_override("font",Sports.DISPLAY)
	clock.add_theme_font_size_override("font_size",33)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clock.size = Vector2(108,68)
	clock.pivot_offset = clock.size*.5
	clock.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	ticket.size = Vector2(398,68)
	ticket.draw.connect(draw_ticket)
	board.draw.connect(draw_board)
	resized.connect(layout)
	for color in [PAPER,Sports.CORAL]:
		var style := Sports.festival_panel(color,18)
		style.set_content_margin_all(0)
		style.shadow_size = 3
		style.shadow_offset = Vector2(0,3)
		cards[color] = style

func player_panel(color: Color, own: bool) -> StyleBoxFlat:
	var style := Sports.festival_panel(color,18)
	style.set_content_margin_all(0)
	style.shadow_size = 3
	style.shadow_offset = Vector2(0,3)
	if own:
		style.border_color = PAPER
		style.set_border_width_all(3)
	return style

func attach(roster: Array, side: int) -> void:
	actors.append_array(roster)
	mirrored = side >= 3
	for actor in actors:
		actor.photo_taken.connect(refresh.bind(actor))
		actor.caught.connect(refresh.bind(actor))
		totals.append(actor.photos)
		panels.append(player_panel((RINGS[actor.slot] as Color).darkened(.2),actor.is_player))
		caught_panels.append(player_panel(Color("6d7885"),actor.is_player))
		visible_slots.append(actor.slot)
	layout()
	board.queue_redraw()

# Online seats are assigned by the host, independently of lobby order.
func set_names(names: Dictionary) -> void:
	visible_slots.clear()
	for actor in actors:
		var slot: int = actor.slot
		if actor.has_meta("vacant"):
			continue
		visible_slots.append(slot)
		if not name_labels.has(slot):
			var label := Label.new()
			label.mouse_filter = MOUSE_FILTER_IGNORE
			label.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
			label.add_theme_font_override("font",Sports.DISPLAY)
			label.add_theme_font_size_override("font_size",21)
			label.add_theme_color_override("font_color",PAPER)
			label.add_theme_color_override("font_outline_color",INK)
			label.add_theme_constant_override("outline_size",6)
			label.clip_text = true
			label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS_FORCE
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.max_lines_visible = 1
			board.add_child(label)
			name_labels[slot] = label
		var nickname := String(names.get(slot,"")).strip_escapes().strip_edges()
		name_labels[slot].text = nickname if not nickname.is_empty() else tr("Bot {number}").format({"number":slot+1})
	layout()
	board.queue_redraw()

func remove(slot: int) -> void:
	visible_slots.erase(slot)
	if name_labels.has(slot):
		name_labels[slot].hide()
	layout()
	board.queue_redraw()

func card_origin(index: int) -> Vector2:
	return Vector2((index%2)*(card_width+12),floori(index/2.0)*66)

func refresh(actor: Node3D) -> void:
	totals[actor.slot] = actor.photos
	board.queue_redraw()

func reset() -> void:
	for actor in actors:
		refresh(actor)
	show()

func layout() -> void:
	var factor := clampf(minf(size.x/1280.0,size.y/720.0),.54,1.45)
	var margin := 22.0*factor
	ticket.scale = Vector2.ONE*factor
	board.scale = ticket.scale
	var columns := 2 if visible_slots.size()>1 else 1
	card_width = 165.0
	if not name_labels.is_empty():
		var available := (size.x/factor-44.0)/columns-6.0
		var limit := minf(available,220.0)
		for slot in visible_slots:
			var width := Sports.DISPLAY.get_string_size(name_labels[slot].text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
			card_width = maxf(card_width,minf(125.0+ceilf(width),limit))
		for index in visible_slots.size():
			var label := name_labels[visible_slots[index]]
			label.position = card_origin(index)+Vector2(67,6)
			label.size = Vector2(card_width-125,48)
	board.size = Vector2(columns*(card_width+12)-12,maxf(0,ceilf(visible_slots.size()/2.0)*66-6))
	ticket.position = Vector2(margin if mirrored else size.x-margin-ticket.size.x*factor,margin)
	board.position = Vector2(size.x-margin-board.size.x*factor if mirrored else margin,size.y-margin-board.size.y*factor)

func update_route(left: float, duration: float) -> void:
	var next := clampf(1.0-left/maxf(.1,duration),0,1)
	var alert := left <= 5.0
	if alert != urgent:
		urgent = alert
		clock.add_theme_color_override("font_color",Color("c73528") if urgent else INK)
	if urgent:
		clock.scale = Vector2.ONE*(1.0+.07*pow(1.0-fposmod(left,1.0),4.0))
	else:
		clock.scale = Vector2.ONE
	if roundi(progress*240) != roundi(next*240) or next == 0.0:
		progress = next
		ticket.queue_redraw()

func draw_ticket() -> void:
	ticket.draw_style_box(cards[PAPER],Rect2(Vector2.ZERO,ticket.size))
	var accent := Color("c73528") if urgent else Sports.BLUE
	for y in range(6,66,10):
		ticket.draw_line(Vector2(110,y),Vector2(110,y+5),Color("c8a989"),2)
	for y in [0,68]:
		ticket.draw_circle(Vector2(110,y),6,Color("091125"),true,-1,true)
	var start := Vector2(140,39)
	var end := Vector2(369,39)
	var train := start.lerp(end-Vector2(22,0),progress)
	ticket.draw_line(start,end,INK,5,true)
	ticket.draw_line(start,start.lerp(end,progress),accent,5,true)
	for i in 6:
		var stop := start.lerp(end,i/5.0)
		ticket.draw_circle(stop,7,accent if i/5.0 <= progress else INK,true,-1,true)
		ticket.draw_circle(stop,3,PAPER,true,-1,true)
	ticket.draw_line(end,Vector2(369,12),INK,2)
	for i in 4:
		for j in 3:
			if (i+j)%2 == 0:
				ticket.draw_rect(Rect2(369+i*4,12+j*4,4,4),INK)
	ticket.draw_set_transform(train)
	ticket.draw_style_box(cards[Sports.CORAL],Rect2(-20,-24,40,24))
	ticket.draw_rect(Rect2(-19,-13,38,11),Sports.CORAL)
	ticket.draw_line(Vector2(-18,-4),Vector2(18,-4),Color("bb3d32"),3)
	ticket.draw_circle(Vector2(16,-8),2,Color("ffd35a"),true,-1,true)
	for x in [-13,-3,7]:
		ticket.draw_rect(Rect2(x,-19,6,10),PAPER)
	for x in [-11,11]:
		ticket.draw_circle(Vector2(x,0),4,INK,true,-1,true)
	ticket.draw_set_transform(Vector2.ZERO)

func draw_board() -> void:
	for index in visible_slots.size():
		var i := visible_slots[index]
		var actor = actors[i]
		var pos := card_origin(index)
		var area := Rect2(pos+Vector2(13,6),Vector2(card_width-13,48))
		var center := pos+Vector2(30,30)
		board.draw_style_box(caught_panels[i] if actor.eliminated else panels[i],area.grow(3) if actor.is_player else area)
		if actor.is_player:
			board.draw_circle(center,33,PAPER,true,-1,true)
		var ring: Color = Color("929ca6") if actor.eliminated else RINGS[i]
		board.draw_circle(center,30,ring,true,-1,true)
		var portrait: Texture2D = actor.presentation.appearance.hud_portrait
		if portrait:
			var side := portrait.get_width()
			var row := side if actor.eliminated and portrait.get_height() >= 2*side else 0
			board.draw_texture_rect_region(portrait,Rect2(center-Vector2.ONE*27,Vector2.ONE*54),Rect2(0,row,side,side))
		if not name_labels.has(i):
			write(pos+Vector2(67,38),tr("P{number}").format({"number":i+1}),22,HORIZONTAL_ALIGNMENT_LEFT,-1)
		write(pos+Vector2(card_width-63,39),tr("%02d") % totals[i],25,HORIZONTAL_ALIGNMENT_RIGHT,49)

func write(at: Vector2, text: String, px: int, align: HorizontalAlignment, width: float) -> void:
	board.draw_string_outline(Sports.DISPLAY,at,text,align,width,px,6,INK)
	board.draw_string(Sports.DISPLAY,at,text,align,width,px,PAPER)
