extends "res://scripts/ui/sports_countdown.gd"
var race: RefCounted
var slot := 0
var rank := 0
var count := 0
var progress := 0.0
var elapsed := 1.0
var card := Sports.festival_panel(CREAM,15)
var track := Sports.festival_panel(CREAM,12)
const Stage = preload("res://scripts/minigames/kangaroo/outback_race.gd").Stage
var stage := -1
var beacon := preload("res://scripts/minigames/kangaroo/presentation/outback_beacon.gd").new()
var notice := ""
var notice_time := 0.
var banner := Sports.festival_panel(INK,12)

func _ready() -> void:
	super()
	start_sound = preload("res://assets/kangaroo/audio/start_horn.res")
	add_child(beacon)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for panel in [card,track]:
		panel.shadow_size = 2
		panel.shadow_offset = Vector2(0,3)
		panel.shadow_color = INK

func _process(delta: float) -> void:
	var changed: bool = stage != race.stages[slot]
	if changed:
		stage = race.stages[slot]
		notice_time = 2.
		beacon.visible = stage != Stage.DONE
		match stage:
			Stage.OUT:
				notice = ""
				beacon.mark(race.checkpoint.global_position+Vector3.UP*.6,Color("18efcb"))
			Stage.CHECKED:
				notice = tr("CHECKPOINT")
				if race.circuit:
					beacon.mark(race.second_checkpoint.global_position+Vector3.UP*.6,Color("18efcb"))
				else:
					beacon.mark(race.turn_origin,Color("ff8926"))
			Stage.SECOND_CHECKED:
				notice = tr("CHECKPOINT")
				beacon.mark(race.turn_origin,Color("ff8926"))
			Stage.RETURN:
				notice = tr("TURN AROUND!")
				var target: Node3D = race.second_checkpoint if race.circuit else race.checkpoint
				beacon.mark(target.global_position+Vector3.UP*.6,Color("18efcb"))
			Stage.BACK_SECOND:
				notice = tr("CHECKPOINT")
				beacon.mark(race.checkpoint.global_position+Vector3.UP*.6,Color("18efcb"))
			Stage.BACK_CHECKED:
				notice = tr("CHECKPOINT")
				beacon.mark(race.home.to_global(Vector3(0,.5,-4.)),Color("ffb322"))
			Stage.DONE:
				notice = tr("FINISH!")
	if notice_time > 0:
		notice_time -= delta
		changed = true
	var previous := elapsed
	if race.countdown > 0:
		elapsed = 0.
	else:
		elapsed += delta
	update_countdown(race.countdown,elapsed)
	if not changed and previous >= .55 and elapsed >= .55 and rank == race.places[slot] and count == race.total and progress == race.progress[slot]:
		return
	rank = race.places[slot]
	count = race.total
	progress = race.progress[slot]
	queue_redraw()

func flag(at: Vector2, unit: float, color: Color) -> void:
	draw_line(at+Vector2(-unit,unit*4.5),at,color,unit*.55,true)
	for row in 3:
		for col in 4:
			var p := at+Vector2(col-row*.2,row)*unit
			var u := Vector2.RIGHT*unit
			var v := Vector2(-.2,1)*unit
			draw_colored_polygon(PackedVector2Array([p,p+u,p+u+v,p+v]),color if (row+col)%2==0 else CREAM)

func _draw() -> void:
	draw_style_box(card,Rect2(24,24,116,54))
	flag(Vector2(43,38),6,Sports.CORAL)
	lettering(Vector2(101,50),tr("%d/%d") % [rank,count],28,INK)
	var width := minf(314.,size.x*.32)
	var start := Vector2((size.x-width)*.5,47)
	var end := start+Vector2.RIGHT*width
	draw_style_box(track,Rect2(start-Vector2(19,18),Vector2(width+56,36)))
	draw_line(start,end,Color("decebd"),7,true)
	var cursor := start.lerp(end,progress)
	if progress > 0:
		draw_line(start,cursor,Sports.BLUE,7,true)
	for pos in race.milestones:
		draw_circle(start.lerp(end,pos),5,INK,true,-1,true)
		draw_circle(start.lerp(end,pos),3,Color("ffd35a") if pos==.5 else Color("35c6bb"),true,-1,true)
	draw_circle(cursor,9,INK,true,-1,true)
	draw_circle(cursor,6,Color("ffd35a") if progress==1 else Sports.CORAL,true,-1,true)
	flag(end+Vector2(15,-9),4,INK)
	var caption := ""
	if notice_time > 0 and notice != "":
		caption = notice
	elif race.returning(slot):
		caption = tr("BACK TO START")
	elif stage == Stage.SECOND_CHECKED or (stage == Stage.CHECKED and not race.circuit):
		caption = tr("TURNAROUND AHEAD")
	if caption != "":
		var px := 22 if notice_time > 0 else 15
		var w := Sports.DISPLAY.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+32
		draw_style_box(banner,Rect2((size.x-w)*.5,76,w,px+14))
		lettering(Vector2(size.x*.5,83+px*.5),caption,px,Color("ffd35a"))
	draw_countdown()
