extends Node3D
const Actor = preload("res://scripts/prototypes/knife_step/fighter.gd")
const Weapon = preload("res://scripts/prototypes/knife_step/knife.gd")
const Catalog = preload("res://scripts/characters/character_catalog.gd")
const Sports = preload("res://scripts/ui/sports_theme.gd")
var actors: Array[CharacterBody3D] = []
var player: CharacterBody3D
var appearance_rng := RandomNumberGenerator.new()
const Bot = preload("res://scripts/prototypes/knife_step/bot.gd")
@export_range(2, 6) var participants := 6
const Layout = preload("res://scripts/prototypes/knife_step/blockout.gd")
const SPAWNS := [
	Vector3(-12, Layout.DECK, 0), Vector3(12, Layout.DECK, 0),
	Vector3(6, 0, 10.5), Vector3(-6, 0, -10.5),
	Vector3(6, 0, -10.5), Vector3(-6, 0, 10.5)
]
const SLOTS := {2: [0, 1], 3: [0, 2, 4], 4: [0, 1, 2, 3], 5: [0, 1, 2, 3, 5], 6: [0, 1, 2, 3, 4, 5]}
var bots: Array[Node] = []
var layout := Layout.new()
var routes := layout.routes
var overview := Camera3D.new()
var panel := Control.new()
var intro := Control.new()
var sidebar := preload("res://scripts/ui/match_sidebar.gd").new()
var result := preload("res://scripts/ui/match_result.gd").new()
var match_hud := preload("res://scripts/prototypes/knife_step/knife_hud.gd").new()
signal standings_changed(health: int, survivors: int, total: int)
var title := Label.new()
var instructions := Label.new()
var button := Button.new()
var running := false
var finished := false
var result_delay := Timer.new()
var started := false
const Feedback = preload("res://scripts/prototypes/knife_step/combat_feedback.gd")
var blade_sound := Feedback.new()
var sparks := CPUParticles3D.new()

func _ready() -> void:
	result_delay.one_shot = true
	result_delay.timeout.connect(show_menu)
	add_child(result_delay)
	add_child(layout)
	add_child(overview)
	overview.position.y = 25
	overview.rotation.x = -PI / 2
	var roster := draw_roster()
	for team in participants:
		var actor := Actor.new()
		actor.appearance = roster[team]
		actor.team_id = team
		actor.is_player = team == 0
		add_child(actor)
		actors.append(actor)
		spawn_fighter(team)
		if team > 0:
			var controller := Bot.new()
			controller.routes = routes
			add_child(controller)
			bots.append(controller)
		actor.landed.connect(hit)
		actor.close_call.connect(near_miss)
		var sound := preload("res://scripts/prototypes/knife_step/combat_feedback.gd").new()
		actor.add_child(sound)
		actor.swung.connect(func(): sound.play("sweep"))
	player = actors[0]
	layout.yard.bind_contacts(actors)
	for actor in actors:
		for other in actors:
			if other.team_id != actor.team_id:
				actor.opponents.append(other)
	add_child(blade_sound)
	blade_sound.audio.volume_db = -6
	sparks.emitting = false
	sparks.one_shot = true
	sparks.amount = 14
	sparks.explosiveness = 1.0
	sparks.lifetime = 0.16
	sparks.direction = Vector3.UP
	sparks.spread = 105
	sparks.initial_velocity_min = 0.45
	sparks.initial_velocity_max = 1.55
	sparks.particle_flag_align_y = true
	sparks.scale_amount_min = 0.45
	sparks.scale_amount_max = 1.0
	var fleck := BoxMesh.new()
	fleck.size = Vector3(0.003, 0.022, 0.003)
	var gold := Weapon.material(Color("ffd35a"))
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fleck.material = gold
	sparks.mesh = fleck
	add_child(sparks)
	var hud := CanvasLayer.new()
	add_child(hud)
	match_hud.hearts.capacity = Actor.MAX_LIFE
	hud.add_child(match_hud)
	player.dash_charge_changed.connect(match_hud.set_charge)
	standings_changed.connect(match_hud.set_standings)
	hud.add_child(panel)
	panel.theme = Sports.festival_theme()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_child(intro)
	intro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Sports.backdrop(intro)
	var center := CenterContainer.new()
	intro.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := PanelContainer.new()
	center.add_child(card)
	var column := VBoxContainer.new()
	card.add_child(column)
	column.add_child(Sports.stripes())
	column.add_child(title)
	Sports.heading(title, 30)
	column.add_child(instructions)
	column.add_child(button)
	button.pressed.connect(play)
	title.text = tr("Knife Step")
	button.text = tr("Ready")
	instructions.text = tr("Last one standing wins. You have %d HP.\nMouse to look · WASD to move · Space to jump\nLeft click · Quick cut (1)     Right click · Heavy cut (2)\nHits from behind deal 1 extra damage.\nShift + WASD to dash. Dash during windup to feint.\nAttack during a dash for a thrust (W),\ncross cut (A/D) or retreat cut (S).") % Actor.MAX_LIFE
	var home := [tr("Main Menu"),Sports.open_main_menu.bind(self)]
	panel.add_child(sidebar)
	sidebar.setup(tr("Paused"),[[tr("Resume"),play],home],tr("WASD: move · Space: jump\nLeft click: quick cut · Right click: heavy cut\nShift + WASD: dash\nDash during windup to feint\nAttack during a dash for a special cut"))
	panel.add_child(result)
	result.set_actions([[tr("Play Again"),play],home])
	show_menu()

func show_menu() -> void:
	running = false
	match_hud.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	panel.show()
	intro.visible = not started
	if finished:
		var won: bool = player.life > 0
		result.present(tr("VICTORY!") if won else tr("NICE TRY!"),won)
	elif started:
		sidebar.open()
	else:
		button.grab_focus()

func draw_roster() -> Array[Catalog.Appearance]:
	return Catalog.varied_roster("knife_step", participants, appearance_rng.randi())

# A rematch always gives the local player another look.
func change_looks() -> void:
	var roster := draw_roster()
	while roster[0] == player.appearance:
		roster = draw_roster()
	for index in actors.size():
		if actors[index].appearance != roster[index]:
			actors[index].wear(roster[index])

func play() -> void:
	result_delay.stop()
	if finished:
		change_looks()
	if finished or not started:
		for index in actors.size():
			spawn_fighter(index)
		player.camera.make_current()
		standings_changed.emit(player.life, actors.size(), actors.size())
		for controller in bots:
			controller.reset()
	finished = false
	started = true
	running = true
	panel.hide()
	sidebar.close()
	result.dismiss()
	match_hud.show()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func hit(source: CharacterBody3D, victim: CharacterBody3D) -> void:
	if not running or victim.life <= 0:
		return
	victim.life = maxi(0, victim.life - source.damage_against(victim))
	source.confirm_contact()
	victim.react_to_cut(source)
	var survivors := 0
	for actor in actors:
		if actor.life > 0:
			survivors += 1
	standings_changed.emit(player.life, survivors, actors.size())
	if victim.life > 0:
		return
	victim.fall(source)
	if victim == player:
		overview.make_current()
	if survivors <= 1:
		match_hud.hide()
		finished = true
		running = false
		result_delay.start(1.0)

func movement() -> Vector2:
	return Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))).limit_length()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_ESCAPE and event.pressed and not event.echo and running:
		show_menu()
	if not running:
		return
	if player.life <= 0:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SHIFT:
			player.request_step(movement())
		elif event.physical_keycode == KEY_SPACE:
			player.request_jump()
	elif event is InputEventMouseMotion:
		player.look(event.screen_relative)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			player.request_cut()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			player.request_cut(true)

func _physics_process(delta: float) -> void:
	if running:
		player.advance(delta, movement(), true)
		for index in bots.size():
			var fighter := actors[index + 1]
			if fighter.life > 0:
				bots[index].tick(fighter, actors, delta, true)
		resolve_contacts()

func resolve_contacts() -> void:
	# Evaluate both sides after movement, before applying damage.
	for actor in actors:
		if actor.impact_pending:
			actor.select_contact()
	for actor in actors:
		var other = actor.impact_target
		if other != null and other.impact_pending and other.impact_target == actor:
			clash(actor, other, actor.visual_contact.lerp(other.visual_contact, 0.5))
	for actor in actors:
		if actor.impact_pending and running:
			actor.resolve_contact()

func clash(first: CharacterBody3D, second: CharacterBody3D, point: Vector3) -> void:
	first.rebound()
	second.rebound()
	blade_sound.global_position = point
	blade_sound.audio.pitch_scale = 1.0
	blade_sound.play("clash")
	# The hit rays run at chest height. Show the flash higher along the blades.
	sparks.global_position = point + Vector3.UP * 0.23
	sparks.restart()
	sparks.emitting = true

func near_miss(target: CharacterBody3D, point: Vector3) -> void:
	target.dodge_feedback(point)
	blade_sound.global_position = point
	blade_sound.audio.pitch_scale = 1.48
	blade_sound.play("sweep")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and running and is_processing_unhandled_input():
		show_menu()

func spawn_fighter(index: int) -> void:
	var at: Vector3 = SPAWNS[SLOTS[participants][index]]
	var actor := actors[index]
	actor.show()
	actor.collision_layer = 4
	var focus := Vector3(0, 0, Layout.BRIDGE_Z) if at.y > 0 else Vector3.ZERO
	actor.restart(at, atan2(at.x - focus.x, at.z - focus.z))


