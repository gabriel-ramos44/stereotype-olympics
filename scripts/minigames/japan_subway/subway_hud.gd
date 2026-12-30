extends CanvasLayer
## Event-driven local feedback. Capture progress is contextual; photo totals stay outside the aisle.

const Sports = preload("res://scripts/ui/sports_theme.gd")
const FocusRing = preload("res://scripts/minigames/japan_subway/subway_focus_ring.gd")
const SHUTTER_SOUND = preload("res://assets/standalone-sounds/camera_shutter.mp3")
const ERROR_SOUND = preload("res://assets/standalone-sounds/error.mp3")
signal ready_pressed
signal replay_pressed
var root: Control
var intro: PanelContainer
var result: PanelContainer
var result_title: Label
var result_detail: Label
var focus_ring: FocusRing
var feedback_audio: AudioStreamPlayer
var replay_button: Button
var ready_button: Button
var instructions: Label
var route := preload("res://scripts/minigames/japan_subway/subway_ticket.gd").new()
var clock_panel: Control
var clock_label: Label
var backdrop: ColorRect
var alert := Control.new()
var sweat := Control.new()
var sweat_motion: Tween
var alert_motion: Tween
var countdown := Control.new()
var tick := AudioStreamPlayer.new()
var launch: Tween
var exit_phase := 0.0
var countdown_left := 0.0
var marker_target: Node3D
var view: Camera3D
var marker_style := Sports.festival_panel(Color("c73528"),15)

func _ready() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Sports.make_theme()
	add_child(root)
	backdrop = Sports.backdrop(root)
	feedback_audio = AudioStreamPlayer.new()
	feedback_audio.name = "PhotoFeedbackAudio"
	feedback_audio.volume_db = -6.0
	add_child(feedback_audio)
	focus_ring = FocusRing.new()
	root.add_child(focus_ring)
	focus_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(alert)
	alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alert.draw.connect(draw_alert)
	alert.hide()
	root.add_child(sweat)
	sweat.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sweat.draw.connect(draw_sweat)
	sweat.hide()
	intro = centered_panel(Vector2(480, 310))
	var intro_box := VBoxContainer.new()
	intro_box.add_theme_constant_override("separation", 14)
	intro.add_child(intro_box)
	intro_box.add_child(Sports.stripes())
	intro_box.add_child(label(tr("Candid Commute"), 40))
	instructions = label("", 16)
	instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	intro_box.add_child(instructions)
	ready_button = Button.new()
	ready_button.text = tr("Ready")
	ready_button.custom_minimum_size.y = 48
	ready_button.pressed.connect(func():
		intro.hide()
		ready_pressed.emit())
	intro_box.add_child(ready_button)
	result = centered_panel(Vector2(400, 246))
	var result_box := VBoxContainer.new()
	result_box.add_theme_constant_override("separation", 18)
	result.add_child(result_box)
	result_box.add_child(Sports.stripes())
	result_title = label("", 34)
	result_detail = label("", 17)
	result_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	result_box.add_child(result_title)
	result_box.add_child(result_detail)
	replay_button = Button.new()
	replay_button.text = tr("Play Again")
	replay_button.custom_minimum_size.y = 48
	replay_button.pressed.connect(func(): replay_pressed.emit())
	result_box.add_child(replay_button)
	result.hide()
	tick.stream = preload("res://assets/kenney_interface-sounds/Audio/tick_002.ogg")
	tick.volume_db = -8.0
	add_child(tick)
	root.add_child(countdown)
	countdown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	countdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	countdown.draw.connect(draw_countdown)
	countdown.hide()
	marker_style.set_content_margin_all(0)
	root.add_child(route)
	clock_panel = route.ticket
	clock_label = route.clock
	route.hide()
	intro.visibility_changed.connect(refresh_backdrop)
	result.visibility_changed.connect(refresh_backdrop)
	refresh_backdrop()
	ready_button.grab_focus()

func refresh_backdrop() -> void:
	backdrop.visible = intro.visible or result.visible

func label(value: String, font_size: int) -> Label:
	var item := Label.new()
	item.text = value
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.add_theme_font_size_override("font_size", font_size)
	if font_size >= 28:
		Sports.heading(item, font_size)
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return item

func centered_panel(dimensions: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.offset_left = -dimensions.x * 0.5
	panel.offset_right = dimensions.x * 0.5
	panel.offset_top = -dimensions.y * 0.5
	panel.offset_bottom = dimensions.y * 0.5
	return panel

func attach_player(player: Node3D) -> void:
	player.focus_missed.connect(show_photo_feedback.bind(false))
	player.state_changed.connect(func(): refresh_capture(player))
	player.caught.connect(func(): refresh_capture(player))
	player.photo_taken.connect(show_photo_feedback.bind(true))

func configure_round(duration: float) -> void:
	instructions.text = tr("Take as many photos as you can in {seconds}s!\nHold left mouse or Space to focus.\nRelease when the focus marks align and turn green.\nLower your phone before they look up!").format({"seconds": ceili(duration)})

func refresh_time(seconds: int) -> void:
	clock_label.text = tr("{minutes}:{seconds}").format({"minutes": seconds / 60, "seconds": "%02d" % (seconds % 60)})

func refresh_capture(player: Node3D) -> void:
	if player.raised or player.eliminated:
		focus_ring.clear_feedback()
		feedback_audio.stop()

func show_photo_feedback(success: bool) -> void:
	feedback_audio.stream = SHUTTER_SOUND if success else ERROR_SOUND
	feedback_audio.play()
	focus_ring.show_feedback(success, maxf(0.45, feedback_audio.stream.get_length()))

func show_result(player: Node3D, winners: Array[int], team_photos: int, solo: bool, team_match: bool) -> void:
	focus_ring.clear_feedback()
	feedback_audio.stop()
	clear_alert()
	clear_countdown()
	route.hide()
	clock_panel.hide()
	if player.eliminated:
		result_title.text = tr("CAUGHT!")
	elif solo:
		result_title.text = tr("TIME'S UP!")
	elif winners.has(player.team_id):
		result_title.text = tr("TIE!") if winners.size() > 1 else tr("YOU WIN!")
	else:
		result_title.text = tr("NICE TRY!")
	result_detail.text = tr("Your photos: {count}\nTeam photos: {team_count}").format({"count": player.photos, "team_count": team_photos}) if team_match else tr("Your photos: {count}").format({"count": player.photos})
	result.show()
	replay_button.grab_focus()

func show_alert(target: Node3D, reader: Node3D, camera: Camera3D) -> void:
	if result.visible:
		return
	clear_alert()
	var factor := clampf(root.size.y/720.0,0.6,1.6)
	alert.position = camera.unproject_position(reader.global_position+Vector3.UP*1.97)
	alert.scale = Vector2.ONE*factor*.4
	alert.modulate.a = 1.0
	alert.show()
	alert_motion = alert.create_tween()
	var side := -1.0 if camera.unproject_position(target.global_position).x < alert.position.x else 1.0
	sweat.rotation = -side*.26
	sweat.show()
	move_sweat(0.0,target,camera,side)
	alert_motion.tween_property(alert,"scale",Vector2.ONE*factor,.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	alert_motion.tween_interval(.31)
	alert_motion.tween_property(alert,"modulate:a",0.0,.16)
	alert_motion.parallel().tween_property(alert,"position:y",alert.position.y-12*factor,.16)
	alert_motion.tween_callback(alert.hide)
	sweat_motion = sweat.create_tween()
	sweat_motion.tween_method(move_sweat.bind(target,camera,side),0.0,1.0,.8)
	sweat_motion.tween_callback(sweat.hide)

func move_sweat(t: float, target: Node3D, camera: Camera3D, side: float) -> void:
	if not is_instance_valid(target) or not is_instance_valid(camera):
		sweat.hide()
		return
	var factor := clampf(root.size.y/720.0,.6,1.6)
	sweat.position = camera.unproject_position(target.face_position()) + Vector2(side*29,-36+24*t*t)*factor
	sweat.scale = Vector2.ONE*factor*lerpf(.25,1.0,smoothstep(0.0,.17,t))
	sweat.modulate.a = 1.0-smoothstep(.68,1.0,t)

func draw_sweat() -> void:
	var shape := PackedVector2Array([Vector2(0,-13),Vector2(5,-5),Vector2(7,0),Vector2(7,4),Vector2(5,7),Vector2(2,9),Vector2(-2,9),Vector2(-5,7),Vector2(-7,4),Vector2(-7,0),Vector2(-5,-5),Vector2(0,-13)])
	sweat.draw_colored_polygon(shape,Color("52d6ff"))
	sweat.draw_polyline(shape,Color("17466b"),1.8,true)
	sweat.draw_line(Vector2(-3,0),Vector2(-3,4),Color.WHITE,2.5,true)

func clear_alert() -> void:
	if sweat_motion:
		sweat_motion.kill()
	sweat.hide()
	if alert_motion:
		alert_motion.kill()
	alert.hide()

func draw_alert() -> void:
	for side in [-1,1]:
		alert.draw_set_transform(Vector2(side*10,0),side*.23,Vector2.ONE*(1.0 if side<0 else .81))
		for layer in 3:
			var color: Color = [Sports.INK,Sports.PALE,Color("ed4939") if side<0 else Color("ffba20")][layer]
			var border := [4.5,3.0,0.0][layer] as float
			alert.draw_line(Vector2(0,-38),Vector2(0,-17),color,10+2*border,true)
			for y in [-38,-17,-5]:
				alert.draw_circle(Vector2(0,y),5+border,color,true,-1,true)
	alert.draw_set_transform(Vector2.ZERO)

func reset() -> void:
	clear_countdown()
	clear_alert()
	intro.hide()
	result.hide()
	focus_ring.clear_feedback()
	feedback_audio.stop()
	route.reset()
	clock_panel.show()

func clear_countdown() -> void:
	if launch:
		launch.kill()
	tick.stop()
	countdown_left = 0.0
	exit_phase = 0.0
	countdown.modulate.a = 1.0
	countdown.hide()

func show_countdown(remaining: float, player: Node3D, camera: Camera3D) -> void:
	var previous := ceili(countdown_left)
	countdown_left = remaining
	marker_target = player
	view = camera
	countdown.show()
	countdown.queue_redraw()
	var beat := ceili(remaining)
	if beat == previous:
		return
	if beat > 0:
		tick.pitch_scale = 1.0 + (3-beat)*0.075
		tick.play()
	else:
		# Gameplay and the chime start immediately. Only the HUD eases out.
		tick.stop()
		launch = countdown.create_tween()
		launch.tween_method(animate_launch,0.0,1.0,0.58)
		launch.tween_callback(countdown.hide)

func animate_launch(t: float) -> void:
	exit_phase = t
	countdown.modulate.a = 1.0-smoothstep(0.54,1.0,t)
	countdown.queue_redraw()

func draw_countdown() -> void:
	var viewport_size := countdown.size
	var factor := clampf(minf(viewport_size.x/1280.0,viewport_size.y/720.0),0.62,1.5)
	var phase := ceilf(countdown_left)-countdown_left
	var go := countdown_left <= 0.0
	var pop := 1.0+.11*(1.0-smoothstep(0.0,.23,phase))
	if go:
		pop = .93+.22*smoothstep(0.0,.2,exit_phase)-.15*smoothstep(.2,.52,exit_phase)
	var center := Vector2(viewport_size.x*.5,(82-18*smoothstep(.54,1.0,exit_phase))*factor)
	countdown.draw_set_transform(center,0,Vector2.ONE*factor*pop)
	countdown.draw_circle(Vector2(0,4),51,Color(0,0,0,.23),true,-1,true)
	countdown.draw_circle(Vector2.ZERO,51,Sports.PALE,true,-1,true)
	if go:
		countdown.draw_circle(Vector2.ZERO,46,Sports.BLUE,true,-1,true)
		countdown.draw_string(Sports.DISPLAY,Vector2(-46,13),tr("GO!"),HORIZONTAL_ALIGNMENT_CENTER,92,37,Sports.PALE)
	else:
		countdown.draw_arc(Vector2.ZERO,44,-PI/2,-PI/2+TAU*(1-phase),72,Sports.BLUE,6,true)
		countdown.draw_string(Sports.DISPLAY,Vector2(-40,21),tr("%d") % ceili(countdown_left),HORIZONTAL_ALIGNMENT_CENTER,80,62,Sports.INK)
	var shrink := 1.0-smoothstep(0.0,.56,exit_phase)
	if shrink > .01:
		var tip := view.unproject_position(marker_target.global_position+Vector3.UP*1.56)
		tip.y -= factor*(6.0+5.0*sin(phase*PI))
		countdown.draw_set_transform(tip,0,Vector2.ONE*factor*shrink)
		countdown.draw_style_box(marker_style,Rect2(-43,-54,86,39))
		countdown.draw_colored_polygon(PackedVector2Array([Vector2(-13,-18),Vector2(13,-18),Vector2.ZERO]),Color("c73528"))
		countdown.draw_string(Sports.DISPLAY,Vector2(-43,-26),tr("YOU"),HORIZONTAL_ALIGNMENT_CENTER,86,23,Sports.PALE)
