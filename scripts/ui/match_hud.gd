extends CanvasLayer
const Sports = preload("res://scripts/ui/sports_theme.gd")
const Hearts = preload("res://scripts/ui/player_hearts.gd")
const Ammo = preload("res://scripts/ui/player_ammo.gd")
const Ribbon = preload("res://scripts/ui/power_ribbon.gd")
var arena: Node3D
var root: Control
var status: PanelContainer
var hearts: Control
var clock := preload("res://scripts/ui/india_clock.gd").new()
var hit_pulse: Tween
var power: Control
var result: PanelContainer
var result_title: Label
var result_shown := false
var sound: AudioStreamPlayer
var capture_hint: PanelContainer
var crosshair: Label
var previous_health := 3
var ammo_icons: Control
var ammo_label: Label
var last_refill_second := -1
var overlay: Control
var pause_card: PanelContainer
var resume_button: Button
var replay_button: Button
var victory_accent: Control

func label(text: String, font_size := 18, color := Sports.FESTIVAL_INK, display := false) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if display:
		item.add_theme_font_override("font", Sports.DISPLAY)
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return item

func place(item: Control, anchor: Vector2, offset: Vector2, dimensions: Vector2) -> void:
	root.add_child(item)
	item.anchor_left = anchor.x
	item.anchor_right = anchor.x
	item.anchor_top = anchor.y
	item.anchor_bottom = anchor.y
	item.offset_left = offset.x
	item.offset_top = offset.y
	item.offset_right = offset.x + dimensions.x
	item.offset_bottom = offset.y + dimensions.y
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Sports.festival_theme()
	add_child(root)
	sound = AudioStreamPlayer.new()
	sound.volume_db = -14
	add_child(sound)
	status = PanelContainer.new()
	place(status, Vector2.ZERO, Vector2(24, 24), Vector2(120, 68))
	var surface := Sports.festival_panel(Sports.FESTIVAL_CREAM, 10)
	surface.shadow_size = 2
	surface.shadow_offset = Vector2(0, 3)
	surface.shadow_color = Sports.FESTIVAL_INK
	surface.set_content_margin_all(0)
	status.add_theme_stylebox_override("panel", surface)
	var icons := Control.new()
	icons.custom_minimum_size = Vector2(120, 68)
	icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.add_child(icons)
	hearts = Hearts.new()
	icons.add_child(hearts)
	hearts.position = Vector2(12, 7)
	hearts.size = Vector2(96, 25)
	hearts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_icons = Ammo.new()
	icons.add_child(ammo_icons)
	ammo_icons.position = Vector2(10, 38)
	ammo_icons.size = Vector2(100, 23)
	ammo_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_label = label("", 13, Sports.FESTIVAL_CREAM)
	ammo_label.add_theme_color_override("font_outline_color", Sports.FESTIVAL_INK)
	ammo_label.add_theme_constant_override("outline_size", 4)
	place(ammo_label, Vector2.ZERO, Vector2(24, 98), Vector2(120, 22))
	power = Ribbon.new()
	place(power, Vector2.ZERO, Vector2.ZERO, Vector2(236, 52))
	power.scale = Vector2(0.75, 0.75)
	power.modulate.a = 0
	crosshair = label("·", 26, Color(1, 1, 1, 0.8))
	place(crosshair, Vector2(0.5, 0.5), Vector2(-5, -18), Vector2(10, 36))
	crosshair.add_theme_color_override("font_outline_color", Sports.FESTIVAL_INK)
	crosshair.add_theme_constant_override("outline_size", 2)
	capture_hint = PanelContainer.new()
	place(capture_hint, Vector2(0.5, 1), Vector2(-150, -66), Vector2(300, 42))
	capture_hint.add_child(label(tr("Click to resume  •  Esc to pause"), 14))
	root.add_child(clock)
	clock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hearts.pivot_offset = hearts.size*.5
	build_overlays()
	arena.player.health_changed.connect(refresh_health)
	arena.player.ammo_changed.connect(refresh_ammo)
	arena.round_ended.connect(show_result)
	arena.pause_changed.connect(show_pause)
	refresh_health(arena.player.health)
	refresh_ammo(arena.player.ammo)

func make_card() -> PanelContainer:
	var card := PanelContainer.new()
	overlay.add_child(card)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.offset_left = -496
	card.offset_right = -96
	card.offset_top = -136
	card.offset_bottom = 136
	return card

func card_box(card: PanelContainer) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	card.add_child(box)
	return box

func button(text: String, box: VBoxContainer, action: Callable, secondary := false) -> Button:
	var item := Button.new()
	item.text = text
	item.custom_minimum_size.y = 48
	item.add_theme_font_size_override("font_size", 21)
	if secondary:
		for state in ["normal", "hover", "pressed"]:
			var style := Sports.festival_panel(Sports.FESTIVAL_CREAM if state == "normal" else Color("e6ddcf"), 7)
			style.set_border_width_all(2)
			style.border_color = Sports.FESTIVAL_INK
			style.set_content_margin_all(10)
			style.shadow_size = 0
			item.add_theme_stylebox_override(state, style)
	box.add_child(item)
	item.pressed.connect(action)
	item.mouse_entered.connect(func(): play_sound("select_001"))
	return item

func build_overlays() -> void:
	overlay = Control.new()
	root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scrim := ColorRect.new()
	overlay.add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.04, 0.09, 0.17, 0.65)
	pause_card = make_card()
	var box := card_box(pause_card)
	box.add_child(Sports.stripes())
	box.add_child(label(tr("Paused"), 52, Sports.FESTIVAL_INK, true))
	resume_button = button(tr("Resume"), box, func(): arena.set_match_paused(false))
	button(tr("Restart"), box, restart, true)
	result = make_card()
	box = card_box(result)
	victory_accent = Control.new()
	victory_accent.custom_minimum_size.y = 18
	victory_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(victory_accent)
	victory_accent.draw.connect(draw_victory_accent)
	victory_accent.resized.connect(victory_accent.queue_redraw)
	result_title = label("", 46, Sports.FESTIVAL_INK, true)
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(result_title)
	replay_button = button(tr("Play Again"), box, restart)
	pause_card.hide()
	result.hide()
	overlay.hide()

func draw_victory_accent() -> void:
	var center := Vector2(victory_accent.size.x / 2, 19)
	for i in range(5):
		var angle := PI + PI * float(i) / 4
		var direction := Vector2(cos(angle), sin(angle))
		victory_accent.draw_line(center + direction * 9, center + direction * 18, Color("ffd35a"), 4, true)

func restart() -> void:
	if arena.has_meta("online"):
		return
	get_tree().paused = false
	get_tree().reload_current_scene()

func show_pause(value: bool) -> void:
	overlay.visible = value or result_shown
	pause_card.visible = value and not result_shown
	set_match_visible(not value and not result_shown)
	if value:
		resume_button.grab_focus()
	else:
		resume_button.release_focus()

func set_match_visible(value: bool) -> void:
	clock.visible = value
	status.visible = value
	ammo_label.visible = value and arena.player.ammo == 0
	if not value:
		power.hide()
		crosshair.hide()
		capture_hint.hide()

func _input(event: InputEvent) -> void:
	if arena.has_meta("online"):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and not result_shown:
			arena.set_match_paused(not arena.match_paused)
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_R:
			restart()
			get_viewport().set_input_as_handled()

func play_sound(file: String) -> void:
	sound.stream = load("res://assets/kenney_interface-sounds/Audio/" + file + ".ogg")
	sound.play()

func refresh_health(value: int) -> void:
	hearts.health = value
	if hearts.health < previous_health:
		play_sound("click_002")
		if hit_pulse:
			hit_pulse.kill()
		hit_pulse = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
		hit_pulse.tween_property(hearts,"scale",Vector2.ONE*1.12,.065)
		hit_pulse.tween_property(hearts,"scale",Vector2.ONE,.21).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	previous_health = hearts.health

func _process(delta: float) -> void:
	if arena.match_paused or result_shown:
		return
	clock.refresh(arena.countdown_left,arena.time_left,arena.round_duration)
	if arena.countdown_left > 0:
		capture_hint.hide()
		crosshair.hide()
		return
	if arena.player.ammo == 0:
		var seconds := ceili(maxf(0, arena.player.EMERGENCY_DELAY - arena.player.empty_time))
		if seconds != last_refill_second:
			last_refill_second = seconds
			ammo_label.text = tr("Refill in %ds") % seconds
	var show_power: bool = arena.charging and not arena.finished
	power.modulate.a = move_toward(power.modulate.a, 1.0 if show_power else 0.0, delta * 7)
	power.visible = power.modulate.a > 0
	capture_hint.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not arena.finished
	crosshair.visible = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not arena.finished and arena.player.health > 0
	if not power.visible:
		return
	power.amount = arena.charge
	var feet: Vector2 = arena.camera.unproject_position(arena.player.global_position)
	var viewport_size := get_viewport().get_visible_rect().size
	var ribbon_size := power.size * power.scale
	var ribbon_position := feet + Vector2(-ribbon_size.x / 2, 6)
	ribbon_position.x = clampf(ribbon_position.x, 24, viewport_size.x - ribbon_size.x - 24)
	ribbon_position.y = clampf(ribbon_position.y, 24, viewport_size.y - ribbon_size.y - 24)
	power.position = ribbon_position

func refresh_ammo(value: int) -> void:
	last_refill_second = -1
	ammo_icons.ammo = value
	ammo_label.visible = value == 0 and not result_shown and not arena.match_paused

func show_result(won: bool) -> void:
	if result_shown:
		return
	result_shown = true
	result_title.text = tr("VICTORY!") if won else tr("NICE TRY!")
	victory_accent.visible = won
	overlay.show()
	pause_card.hide()
	result.show()
	set_match_visible(false)
	replay_button.grab_focus()
	result.modulate.a = 0
	create_tween().tween_property(result, "modulate:a", 1.0, 0.2)
	play_sound("confirmation_001")

func _exit_tree() -> void:
	if is_instance_valid(sound):
		sound.stop()
		sound.stream = null
