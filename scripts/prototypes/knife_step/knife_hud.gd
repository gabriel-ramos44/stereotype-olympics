extends Control

const Sports = preload("res://scripts/ui/sports_theme.gd")
const AQUA := Color("35c6bb")
const SHADOW := Color("09182a80")
var hearts := preload("res://scripts/ui/player_hearts.gd").new()
var clock := preload("res://scripts/ui/india_clock.gd").new()
var card := Sports.festival_panel(Sports.PALE, 22)
var track := Sports.festival_panel(Sports.INK, 9)
var fill := Sports.festival_panel(AQUA, 4)
var meter := Control.new()
var charge := 1.0
var count := ""
var watching := false
var watched_name := ""

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	clock.announce_start = false
	add_child(clock)
	clock.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(hearts)
	hearts.mouse_filter = MOUSE_FILTER_IGNORE
	hearts.position = Vector2(38, 33)
	hearts.size = Vector2(30 + 33 * (hearts.capacity - 1), 25)
	track.shadow_size = 2
	track.shadow_offset = Vector2(0, 2)
	fill.shadow_size = 0
	fill.shadow_offset = Vector2.ZERO
	add_child(meter)
	meter.position = Vector2(50,76)
	meter.size = Vector2(hearts.size.x - 4,8)
	meter.mouse_filter = MOUSE_FILTER_IGNORE
	meter.draw.connect(func():
		if charge > 0.0:
			meter.draw_style_box(fill,Rect2(0,0,meter.size.x*charge,meter.size.y)))
	resized.connect(queue_redraw)

func set_standings(health: int, survivors: int, total: int) -> void:
	hearts.health = health
	hearts.visible = health > 0
	meter.visible = hearts.visible
	count = tr("%d/%d") % [survivors, total]
	queue_redraw()

## Once out, the name of whoever the camera follows. Practice has no names.
func set_watched(active: bool, player_name := "") -> void:
	watching = active
	watched_name = player_name
	queue_redraw()

func draw_watched() -> void:
	var wide := minf(Sports.DISPLAY.get_string_size(watched_name,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x,300)
	var area := Rect2((size.x-wide)*0.5-24,size.y-72,wide+48,44)
	draw_style_box(card,area)
	draw_string(Sports.DISPLAY,Vector2(area.position.x+24,area.get_center().y+8),watched_name,HORIZONTAL_ALIGNMENT_LEFT,wide+1,24,Sports.INK)
func set_charge(value: float) -> void:
	var ready_before := charge >= 1.0
	charge = clampf(value, 0.0, 1.0)
	meter.queue_redraw()
	if ready_before != (charge >= 1.0):
		queue_redraw()

func _draw() -> void:
	var right := size.x-134
	draw_style_box(card, Rect2(right,24,110,42))
	for dx in [21,34]:
		var head := Vector2(right+dx,40)
		draw_circle(head,5.5,Sports.INK,true,-1,true)
		draw_arc(head+Vector2(0,15),7,PI,TAU,16,Sports.INK,5,true)
		draw_rect(Rect2(head.x-7,50,14,6),Sports.INK)
	draw_string(Sports.DISPLAY,Vector2(right+48,54),count,HORIZONTAL_ALIGNMENT_CENTER,51,24,Sports.INK)
	if watching and not watched_name.is_empty():
		draw_watched()
	if not hearts.visible:
		return
	draw_style_box(card, Rect2(24,24,hearts.size.x + 28,42))
	draw_style_box(track, Rect2(24,71,hearts.size.x + 28,18))
	for x in [32,39]:
		draw_polyline(PackedVector2Array([Vector2(x,76),Vector2(x+4,80),Vector2(x,84)]),
			AQUA if charge >= 1.0 else Sports.PALE,2.6,true)
	draw_line(Vector2(53,80),Vector2(47 + meter.size.x,80),Color("445670"),8)
	draw_circle(size*0.5,4,SHADOW,true,-1,true)
	draw_circle(size*0.5,2.5,Sports.PALE,true,-1,true)
