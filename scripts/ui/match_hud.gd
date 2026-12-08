extends CanvasLayer
const Sports = preload("res://scripts/ui/sports_theme.gd")
const Hearts = preload("res://scripts/ui/player_hearts.gd")
const Ammo = preload("res://scripts/ui/player_ammo.gd")
const Ribbon = preload("res://scripts/ui/power_ribbon.gd")
var arena: Node3D
var root: Control
var hearts: Control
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

func label(text: String, font_size := 18, color := Sports.INK) -> Label:
	var item := Label.new()
	item.text = text
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", color)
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
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Sports.make_theme()
	add_child(root)
	sound = AudioStreamPlayer.new()
	sound.volume_db = -14
	add_child(sound)
	hearts = Hearts.new()
	place(hearts, Vector2.ZERO, Vector2(28, 28), Vector2(156, 58))
	ammo_icons = Ammo.new()
	place(ammo_icons, Vector2.ZERO, Vector2(28, 94), Vector2(156, 48))
	ammo_label = label("", 12)
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	place(ammo_label, Vector2.ZERO, Vector2(28, 146), Vector2(156, 20))
	power = Ribbon.new()
	place(power, Vector2.ZERO, Vector2.ZERO, Vector2(236, 52))
	power.modulate.a = 0
	crosshair = label("·", 26, Color(1, 1, 1, 0.8))
	place(crosshair, Vector2(0.5, 0.5), Vector2(-5, -18), Vector2(10, 36))
	crosshair.add_theme_color_override("font_outline_color", Color(0.15, 0.3, 0.4, 0.4))
	crosshair.add_theme_constant_override("outline_size", 2)
	capture_hint = PanelContainer.new()
	place(capture_hint, Vector2(0.5, 1), Vector2(-200, -76), Vector2(400, 48))
	var hint := label(tr("Click to resume  •  R to restart"), 16)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	capture_hint.add_child(hint)
	build_result()
	arena.player.health_changed.connect(refresh_health)
	arena.player.ammo_changed.connect(refresh_ammo)
	arena.round_ended.connect(show_result)
	refresh_health(arena.player.health)
	refresh_ammo(arena.player.ammo)
	root.modulate.a = 0
	create_tween().tween_property(root, "modulate:a", 1.0, 0.2)

func build_result() -> void:
	result = PanelContainer.new()
	place(result, Vector2(0.5, 0.5), Vector2(-200, -102), Vector2(400, 204))
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 24)
	result.add_child(box)
	result_title = label("", 34, Sports.BLUE)
	result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(result_title)
	var replay := Button.new()
	replay.text = tr("Play again  •  R")
	replay.custom_minimum_size.y = 52
	box.add_child(replay)
	replay.pressed.connect(func(): get_tree().reload_current_scene())
	replay.mouse_entered.connect(func(): play_sound("select_001"))
	result.hide()

func play_sound(file: String) -> void:
	sound.stream = load("res://assets/kenney_interface-sounds/Audio/" + file + ".ogg")
	sound.play()

func refresh_health(value: int) -> void:
	hearts.health = value
	if hearts.health < previous_health:
		play_sound("click_002")
	previous_health = hearts.health

func _process(delta: float) -> void:
	if arena.player.ammo == 0:
		var seconds := ceili(maxf(0, arena.player.EMERGENCY_DELAY - arena.player.empty_time))
		if seconds != last_refill_second:
			last_refill_second = seconds
			ammo_label.text = tr("Refill in %ds") % seconds
	power.amount = arena.charge
	var feet: Vector2 = arena.camera.unproject_position(arena.player.global_position)
	var viewport_size := get_viewport().get_visible_rect().size
	var ribbon_position := feet + Vector2(-118, 6)
	ribbon_position.x = clampf(ribbon_position.x, 24, viewport_size.x - power.size.x - 24)
	ribbon_position.y = clampf(ribbon_position.y, 24, viewport_size.y - power.size.y - 24)
	power.position = ribbon_position
	var show_power: bool = arena.charging and not arena.finished
	power.modulate.a = move_toward(power.modulate.a, 1.0 if show_power else 0.0, delta * 7)
	power.visible = power.modulate.a > 0
	capture_hint.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not arena.finished
	crosshair.visible = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not arena.finished and arena.player.health > 0

func refresh_ammo(value: int) -> void:
	last_refill_second = -1
	ammo_icons.ammo = value
	ammo_label.visible = value == 0

func show_result(won: bool) -> void:
	if not result_shown:
		result_shown = true
		result_title.text = tr("VICTORY!") if won else tr("NICE TRY!")
		result.show()
		result.modulate.a = 0
		create_tween().tween_property(result, "modulate:a", 1.0, 0.2)
		play_sound("confirmation_001")

func _exit_tree() -> void:
	if is_instance_valid(sound):
		sound.stop()
		sound.stream = null
