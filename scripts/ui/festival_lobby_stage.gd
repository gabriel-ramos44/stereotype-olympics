extends "res://scripts/ui/festival_bend.gd"
## Private room stage. Each player warms up at the start of one painted lane.
signal event_drawn(event: int)

const Globe = preload("res://scenes/event_globe.tscn")
const Sports = preload("res://scripts/ui/sports_theme.gd")
const PLAYER_COLORS = preload("res://scripts/minigames/japan_subway/subway_ticket.gd").RINGS
const BODY = preload("res://assets/characters/base15.scn")
const CAST := ["japanese_suit", "indian_hero", "australian_surfer", "british_turban", "australian_outback", "japanese_shirt", "indian_male"]
## Compact warm-ups that stay inside a lane. Players change between them and avoid repeating each other.
const WARM_UPS := ["Jog Forward", "Idle Tired", "Drednicolson Arms Akimbo", "Punch Jab", "Idle Look Around", "Idle No", "Idle Talking", "Yes"]
## Folded arms only suit the shirt sleeves.
const FOLDED := "Idle Fold Arms"
const SLEEVES := ["japanese_suit", "japanese_shirt"]
const CHANGE_EVERY := Vector2(5.0, 9.0)
const LANE := 5.6 / 6.0
## Fill from the middle so small rooms stay centred. Colours follow the player.
const LANES := [2, 3, 1, 4, 0, 5]
const PAINT := Vector2(0.36, 1.84)
const SIZE := 0.455
## High enough to stay out of the lobby framing.
const GLOBE_AT := Vector3(0, 5.2, -1)
const LOOK_UP := Vector2(0, 26)
## Camera shift that keeps the whole cast beside the ranking.
const ASIDE := Vector3(-2.76, 0, 3.9)

class Seat:
	var key := ""
	var ready := false
	var athlete: Node3D
	var look := ""
	var clip := ""
	var soles := {}
	var change: Timer
	var title: Label3D
	var note: Label3D

var seats: Array[Seat] = []
var poses: Node3D
var moves: AnimationLibrary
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
	# Load the whole cast with the scene. Reading it as players join freezes the lobby.
	for look in CAST:
		Catalog.variant(look,"original",true)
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

## Each entry has "name", "look" (catalog id), "host" and "ready". Missing or empty entries leave open lanes.
func set_players(players: Array[Dictionary]) -> void:
	for lane in seats.size():
		var seat := seats[lane]
		if lane >= players.size() or players[lane].is_empty():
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
			if not seat.ready:
				seat.clip = pick_warm_up(seat)
			show_state(seat,0.28)
		write_floor(seat.title,player.name)
		var notes := PackedStringArray()
		if player.host:
			notes.append(tr("Host"))
		if player.ready:
			notes.append(tr("Ready"))
		write_floor(seat.note," · ".join(notes))
	refresh_floor()

func clear_seat(seat: Seat) -> void:
	seat.key = ""
	seat.clip = ""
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
	var rig: Skeleton3D = athlete.get_node("Scene/Root/Skeleton3D")
	var animator: AnimationPlayer = athlete.get_node("AnimationPlayer")
	if not moves:
		moves = build_moves(rig)
	animator.add_animation_library("lobby",moves)
	seat.look = look
	for clip in choices(seat)+["ready"]:
		# Running feet leave the ground, so only the real shadow follows them.
		var soles := PackedVector4Array()
		if clip != "Jog Forward":
			animator.play("lobby/"+clip,0.0)
			animator.advance(0.0)
			plant_soles(rig,soles,rig.get_node("Body").skin)
		seat.soles[clip] = soles
	seat.change = Timer.new()
	seat.change.one_shot = true
	seat.change.timeout.connect(change_warm_up.bind(seat))
	athlete.add_child(seat.change)
	seat.clip = pick_warm_up(seat)
	show_state(seat,0.0)
	animator.advance(randf()*moves.get_animation(seat.clip).length)
	# The skin otherwise shows its T-pose for one frame.
	rig.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)

# Every athlete has the same skeleton, so the clips are prepared once.
func build_moves(rig: Skeleton3D) -> AnimationLibrary:
	var source: AnimationPlayer = poses.find_child("AnimationPlayer",true,false)
	var axis := rig.get_bone_global_rest(rig.find_bone("Head")).basis.inverse() * Vector3.RIGHT
	var library := AnimationLibrary.new()
	for id in WARM_UPS+[FOLDED,"ready"]:
		var clip: Animation = source.get_animation("Crouch Idle" if id == "ready" else id).duplicate()
		match id:
			"ready": rotate_pose(clip,"Head",axis,-30)
			"Idle Tired": rotate_pose(clip,"Head",axis,-24)
			"Punch Jab": append_clip(clip,source.get_animation("Punch Cross"))
			"Drednicolson Arms Akimbo": clip = with_arms(source.get_animation("Idle").duplicate(),clip)
			FOLDED: clip = folded_suit_pose(clip,poses.get_node("Scene/Root/Skeleton3D"))
		preload("res://scripts/character_animations.gd").relax_fingers(clip,rig,id == FOLDED)
		clip.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(id,clip)
	return library

func choices(seat: Seat) -> Array:
	return WARM_UPS+[FOLDED] if seat.look in SLEEVES else WARM_UPS

func pick_warm_up(seat: Seat) -> String:
	var taken := seats.map(func(other: Seat): return other.clip)
	return choices(seat).filter(func(clip: String): return clip not in taken).pick_random()

func change_warm_up(seat: Seat) -> void:
	seat.clip = pick_warm_up(seat)
	show_state(seat,0.35)
	refresh_floor()

func show_state(seat: Seat, blend: float) -> void:
	seat.athlete.get_node("AnimationPlayer").play("lobby/ready" if seat.ready else "lobby/"+seat.clip,blend)
	seat.athlete.set_expression(Catalog.Appearance.FaceExpression.FOCUSED if seat.ready else Catalog.Appearance.FaceExpression.NEUTRAL)
	if seat.ready:
		seat.change.stop()
	else:
		seat.change.start(randf_range(CHANGE_EVERY.x,CHANGE_EVERY.y))
## Keep the breathing of a clip and hold the arms of a still pose.
func with_arms(clip: Animation, still: Animation) -> Animation:
	for track in still.get_track_count():
		var path := still.track_get_path(track)
		var joint := String(path.get_concatenated_subnames())
		if still.track_get_type(track) != Animation.TYPE_ROTATION_3D or not ("Arm" in joint or "Hand" in joint or "Shoulder" in joint):
			continue
		var target := clip.find_track(path,Animation.TYPE_ROTATION_3D)
		if target >= 0:
			clip.remove_track(target)
		target = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(target,path)
		clip.rotation_track_insert_key(target,0.0,still.track_get_key_value(track,0))
	return clip

func append_clip(clip: Animation, next: Animation) -> void:
	var start := clip.length
	clip.length += next.length
	for track in next.get_track_count():
		var target := clip.find_track(next.track_get_path(track),next.track_get_type(track))
		if target >= 0:
			for key in next.track_get_key_count(track):
				clip.track_insert_key(target,start+next.track_get_key_time(track,key),next.track_get_key_value(track,key))

func refresh_floor() -> void:
	var tints := PackedVector4Array()
	tints.resize(seats.size())
	var soles := PackedVector4Array()
	for lane in seats.size():
		if seats[lane].athlete:
			# Pigment level that keeps its hue under the stadium lights.
			var tint: Color = PLAYER_COLORS[lane].srgb_to_linear()*0.72
			tints[LANES[lane]] = Vector4(tint.r,tint.g,tint.b,1)
			soles.append_array(seats[lane].soles["ready" if seats[lane].ready else seats[lane].clip])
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
	# The instructions sweep in while the camera still moves.
	flight.parallel().tween_callback(event_drawn.emit.bind(event)).set_delay(0.35)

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

func step_aside(amount: float) -> void:
	camera.position = eye+ASIDE*amount
	var back := Vector2.ONE*ASIDE.z*amount
	focus(Vector2(4.6,7.0)+back,Vector2(6.8,15.0)+back,0.0088,0.25,20)

func step_back(time := 0.6) -> Tween:
	var motion := create_tween()
	motion.tween_method(step_aside,1.0,0.0,time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	return motion

func focus(crease: Vector2, blur: Vector2, size: float, ground: float, taps: int) -> void:
	lens.set_shader_parameter("crease_range",crease)
	lens.set_shader_parameter("blur_range",blur)
	lens.set_shader_parameter("blur_size",size)
	lens.set_shader_parameter("ground_blur",ground)
	lens.set_shader_parameter("blur_taps",taps)
