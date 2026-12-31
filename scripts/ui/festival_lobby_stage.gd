extends "res://scripts/ui/festival_bend.gd"
## Private room stage. Each player warms up at the start of one painted lane.
signal event_drawn(event: int)

const Globe = preload("res://scenes/event_globe.tscn")
const Sports = preload("res://scripts/ui/sports_theme.gd")
const PLAYER_COLORS = preload("res://scripts/minigames/japan_subway/subway_ticket.gd").RINGS
const BODY = preload("res://assets/characters/base15.scn")
const CAST := ["japanese_suit", "indian_hero", "australian_surfer", "british_turban", "australian_outback", "japanese_shirt", "indian_male"]
## Compact warm-ups that stay inside a lane. Folded arms only suit the shirt sleeves.
const WARM_UPS := {"japanese_suit": "Idle Fold Arms", "japanese_shirt": "Idle Fold Arms", "australian_surfer": "Idle Tired", "indian_male": "Idle Tired"}
const LANE := 5.6 / 6.0
## Fill from the middle so small rooms stay centred. Colours follow the player.
const LANES := [2, 3, 1, 4, 0, 5]
const PAINT := Vector2(0.36, 1.84)
const SIZE := 0.455
## High enough to stay out of the lobby framing.
const GLOBE_AT := Vector3(0, 5.2, -1)
const LOOK_UP := Vector2(0, 26)

class Seat:
	var key := ""
	var ready := false
	var athlete: Node3D
	var soles: Array[PackedVector4Array] = []
	var title: Label3D
	var note: Label3D

var seats: Array[Seat] = []
var poses: Node3D
var globe := Globe.instantiate()
var flight: Tween

func _init() -> void:
	eye = Vector3(0, 1.78, 5.75)
	eye_pitch = -7.6
	shadow_range = 11.0
	# The higher camera sees below the horizon, behind the hedges.
	sky.ground_horizon_color = Color("aadeff")
	sky.ground_bottom_color = Color("aadeff")
	focus(Vector2(4.6,7.0),Vector2(6.8,15.0),0.0088,0.25,20)
	# One cascade covers the short range; the distant crowd is out of focus.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	round_detail = Vector2i(8,4)
	for i in 6:
		seats.append(Seat.new())

func place_track(lanes: MeshInstance3D) -> void:
	super(lanes)
	rubber.set_shader_parameter("paint_span",PAINT)

func athletes() -> void:
	globe.position = GLOBE_AT
	globe.hide()
	add_child(globe)
	poses = preload("res://assets/characters/animation_rig.scn").instantiate()
	for lane in seats.size():
		seats[lane].title = floor_text(lane,0.86,0.27)
		seats[lane].note = floor_text(lane,1.48,0.17)
	refresh_floor()

func _exit_tree() -> void:
	super()
	if poses:
		poses.free()
		poses = null

func lane_x(player: int) -> float:
	return (LANES[player]-2.5)*LANE

func floor_text(lane: int, z: float, height: float) -> Label3D:
	var paint := Label3D.new()
	paint.font = Sports.DISPLAY
	paint.font_size = 96
	paint.outline_size = 0
	paint.render_priority = 1 # Draw after the full-screen focus pass.
	paint.pixel_size = height/96.0
	paint.modulate = Sports.FESTIVAL_CREAM
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paint.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	paint.position = Vector3(lane_x(lane),0.006,z)
	paint.rotation.x = -PI*0.5
	add_child(paint)
	return paint

# Road-marking proportions compensate for the low camera. Long names shrink, then trim.
func write_floor(paint: Label3D, text: String) -> void:
	const FULL := 0.74
	const SMALLEST := 0.46
	var width := func(value: String) -> float:
		return Sports.DISPLAY.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,paint.font_size).x*paint.pixel_size
	if width.call(text)*SMALLEST > FULL:
		while text.length() > 1 and width.call(text+"…")*SMALLEST > FULL:
			text = text.left(-1)
		text = text.strip_edges()+"…"
	paint.text = text
	var fit := clampf(FULL/maxf(0.01,width.call(text)),0.0,1.0)
	paint.scale = Vector3(fit,maxf(fit,0.72)*2.3,1)

## Each entry has "name", "look" (catalog id), "host" and "ready". Missing entries leave open lanes.
func set_players(players: Array[Dictionary]) -> void:
	for lane in seats.size():
		var seat := seats[lane]
		if lane >= players.size():
			clear_seat(seat)
			continue
		var player := players[lane]
		var key := "%s/%s" % [player.name,player.look]
		if seat.key != key:
			clear_seat(seat)
			seat.key = key
			seat.ready = player.ready
			add_athlete(seat,lane,player.look)
		elif seat.ready != player.ready:
			seat.ready = player.ready
			show_state(seat,0.28)
		write_floor(seat.title,player.name)
		write_floor(seat.note,tr("Ready") if player.ready else tr("Host") if player.host else "")
	refresh_floor()

func clear_seat(seat: Seat) -> void:
	seat.key = ""
	seat.soles.clear()
	seat.title.text = ""
	seat.note.text = ""
	if seat.athlete:
		seat.athlete.queue_free()
		seat.athlete = null

func add_athlete(seat: Seat, lane: int, look: String) -> void:
	var athlete := BODY.instantiate()
	athlete.appearance = Catalog.variant(look,"original",true)
	athlete.position = Vector3(lane_x(lane),0,0)
	athlete.scale = Vector3.ONE*SIZE
	# Turn slightly towards the camera from the outer lanes.
	athlete.rotation.y = -lane_x(lane)*0.10
	add_child(athlete)
	seat.athlete = athlete
	athlete.pose.material.set_shader_parameter("stadium_light",true)
	var source: AnimationPlayer = poses.find_child("AnimationPlayer",true,false)
	var rig: Skeleton3D = athlete.get_node("Scene/Root/Skeleton3D")
	var animator: AnimationPlayer = athlete.get_node("AnimationPlayer")
	var warm_up: String = WARM_UPS.get(look,"Idle")
	var warm: Animation = source.get_animation(warm_up).duplicate()
	if warm_up == "Idle Fold Arms":
		warm = folded_suit_pose(warm,poses.get_node("Scene/Root/Skeleton3D"))
	var set_pose: Animation = source.get_animation("Crouch Idle").duplicate()
	var axis := rig.get_bone_global_rest(rig.find_bone("Head")).basis.inverse() * Vector3.RIGHT
	rotate_pose(set_pose,"Head",axis,-30)
	if warm_up == "Idle Tired":
		rotate_pose(warm,"Head",axis,-24)
	var library := AnimationLibrary.new()
	for clip in [warm,set_pose]:
		preload("res://scripts/character_animations.gd").relax_fingers(clip,rig,clip == warm and warm_up == "Idle Fold Arms")
		clip.loop_mode = Animation.LOOP_LINEAR
	library.add_animation("warm",warm)
	library.add_animation("ready",set_pose)
	animator.add_animation_library("lobby",library)
	for clip in ["lobby/warm","lobby/ready"]:
		animator.play(clip,0.0)
		animator.advance(0.0)
		var soles := PackedVector4Array()
		plant_soles(rig,soles,rig.get_node("Body").skin)
		seat.soles.append(soles)
	show_state(seat,0.0)
	animator.advance(lane*0.37)

func show_state(seat: Seat, blend: float) -> void:
	seat.athlete.get_node("AnimationPlayer").play("lobby/ready" if seat.ready else "lobby/warm",blend)
	seat.athlete.set_expression(Catalog.Appearance.FaceExpression.FOCUSED if seat.ready else Catalog.Appearance.FaceExpression.NEUTRAL)

func refresh_floor() -> void:
	var tints := PackedVector4Array()
	tints.resize(seats.size())
	var soles := PackedVector4Array()
	for lane in seats.size():
		if seats[lane].athlete:
			# Pigment level that keeps its hue under the stadium lights.
			var tint: Color = PLAYER_COLORS[lane].srgb_to_linear()*0.72
			tints[LANES[lane]] = Vector4(tint.r,tint.g,tint.b,1)
			soles.append_array(seats[lane].soles[int(seats[lane].ready)])
	rubber.set_shader_parameter("lane_paint",tints)
	rubber.set_shader_parameter("footprint_count",soles.size())
	soles.resize(12)
	rubber.set_shader_parameter("footprints",soles)

func lean(turn: Vector2, amount: float) -> void:
	super(turn,amount)
	# Floor text is drawn over the smeared picture, so it fades instead.
	for seat in seats:
		for paint: Label3D in [seat.title,seat.note]:
			paint.modulate.a = clampf(1.0-absf(amount)*5.0,0.0,1.0)

## Whip up to the globe, reveal the given event, then dive into its country.
func draw_event(event: int, seed_value := 0, played: Array[int] = []) -> void:
	show_track()
	globe.show_played(played)
	globe.show()
	flight = leave(LOOK_UP)
	flight.tween_callback(show_globe.bind(event,seed_value))
	flight.tween_method(func(amount: float): lean(LOOK_UP,amount),-1.0,0.0,0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	flight.tween_interval(globe.TOTAL_TIME-0.55)
	flight.tween_property(camera,"position",GLOBE_AT+Vector3(0,0.1,1.75),0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	flight.tween_callback(event_drawn.emit.bind(event))

func show_globe(event: int, seed_value: int) -> void:
	level = 0.0
	camera.position = GLOBE_AT+Vector3(0,0,4.1)
	focus(Vector2.ZERO,Vector2(5.2,6.4),0.034,1.0,48)
	lens.set_shader_parameter("clean_edges",true)
	globe.spin_to(event,seed_value)

func show_track() -> void:
	if flight:
		flight.kill()
	globe.hide()
	globe.reset()
	level = eye_pitch
	camera.position = eye
	focus(Vector2(4.6,7.0),Vector2(6.8,15.0),0.0088,0.25,20)
	lens.set_shader_parameter("clean_edges",false)
	lean(LOOK_UP,0.0)

func focus(crease: Vector2, blur: Vector2, size: float, ground: float, taps: int) -> void:
	lens.set_shader_parameter("crease_range",crease)
	lens.set_shader_parameter("blur_range",blur)
	lens.set_shader_parameter("blur_size",size)
	lens.set_shader_parameter("ground_blur",ground)
	lens.set_shader_parameter("blur_taps",taps)
