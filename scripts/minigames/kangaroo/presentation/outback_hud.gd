extends "res://scripts/ui/sports_countdown.gd"
var race: RefCounted
var slot := 0
var rank := 0
var count := 0
var progress := 0.0
var elapsed := 1.0
const Ink = preload("res://scripts/ui/hud_ink.gd")
const PLACES := ["1st", "2nd", "3rd", "4th", "5th", "6th"]
const Stage = preload("res://scripts/minigames/kangaroo/outback_race.gd").Stage
var stage := -1
var beacon := preload("res://scripts/minigames/kangaroo/presentation/outback_beacon.gd").new()
var notice := ""
var notice_time := 0.

func _ready() -> void:
	super()
	start_sound = preload("res://assets/kangaroo/audio/start_horn.res")
	add_child(beacon)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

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
				notice = ""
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

func flag(at: Vector2, unit: float) -> void:
	draw_rect(Rect2(at,Vector2(4,3)*unit).grow(4),INK)
	for row in 3:
		for col in 4:
			if (row+col)%2 == 0:
				draw_rect(Rect2(at+Vector2(col,row)*unit,Vector2.ONE*unit),CREAM)

func draw_place() -> void:
	if rank < 1:
		return
	var place := tr(PLACES[rank-1]).to_upper()
	var beside := 32.0+Ink.width(place.left(1),66)+4
	Ink.letters(self,Vector2(30,76),place.left(1),66,Ink.YELLOW,0.0,18)
	Ink.letters(self,Vector2(beside,52),place.substr(1),24,Ink.YELLOW,0.0,10)
	Ink.letters(self,Vector2(beside,77),tr("/%d") % count,24,CREAM,0.0,10)

func _draw() -> void:
	draw_place()
	var width := minf(314.,size.x*.32)
	var start := Vector2((size.x-width)*.5,46)
	var end := start+Vector2.RIGHT*width
	var cursor := start.lerp(end,progress)
	draw_line(start-Vector2(5,0),end+Vector2(5,0),INK,19,true)
	draw_line(start,end,Ink.EMPTY,9,true)
	if progress > 0:
		draw_line(start,cursor,Ink.TEAL,9,true)
	for pos in race.milestones:
		draw_circle(start.lerp(end,pos),7,INK,true,-1,true)
		draw_circle(start.lerp(end,pos),4.5,Ink.YELLOW if pos==.5 else CREAM,true,-1,true)
	flag(end+Vector2(14,-9),6)
	draw_circle(cursor,13,INK,true,-1,true)
	draw_circle(cursor,9,Ink.YELLOW if progress==1 else Sports.CORAL,true,-1,true)
	var caption := ""
	if notice_time > 0 and notice != "":
		caption = notice
	elif race.returning(slot):
		caption = tr("BACK TO START")
	elif stage == Stage.SECOND_CHECKED or (stage == Stage.CHECKED and not race.circuit):
		caption = tr("TURNAROUND AHEAD")
	if caption != "":
		var px := 28 if notice_time > 0 else 20
		Ink.letters(self,Vector2(size.x*.5,76+px),caption,px,Ink.YELLOW,.5,12 if notice_time > 0 else 9)
	draw_countdown()
