extends Node3D
const Actor = preload("res://scripts/prototypes/knife_step/fighter.gd")
const Weapon = preload("res://scripts/prototypes/knife_step/knife.gd")
const Catalog = preload("res://scripts/characters/character_catalog.gd")
const Sports = preload("res://scripts/ui/sports_theme.gd")
const Championship = preload("res://scripts/multiplayer/championship.gd")
var actors: Array[CharacterBody3D] = []
var player: CharacterBody3D
var appearance_rng := RandomNumberGenerator.new()
## Online rooms send the same seed to everyone, so the looks match.
var appearance_seed := 0
const Bot = preload("res://scripts/prototypes/knife_step/bot.gd")
@export_range(1, 6) var participant_count := 6
const Layout = preload("res://scripts/prototypes/knife_step/blockout.gd")
const SPAWNS := [
	Vector3(-12, Layout.DECK, 0), Vector3(12, Layout.DECK, 0),
	Vector3(6, 0, 10.5), Vector3(-6, 0, -10.5),
	Vector3(6, 0, -10.5), Vector3(-6, 0, 10.5)
]
const SLOTS := {1: [0], 2: [0, 1], 3: [0, 2, 4], 4: [0, 1, 2, 3], 5: [0, 1, 2, 3, 5], 6: [0, 1, 2, 3, 4, 5]}
var bots: Array[Node] = []
var layout := Layout.new()
var routes := layout.routes
var overview := preload("res://scripts/prototypes/knife_step/watch_camera.gd").new()
var panel := Control.new()
var intro := Control.new()
var sidebar := preload("res://scripts/ui/match_sidebar.gd").new()
var hud := Screen.new()
var result := hud.result
var match_hud := preload("res://scripts/prototypes/knife_step/knife_hud.gd").new()
signal standings_changed(health: int, survivors: int, total: int)
signal life_taken(source: CharacterBody3D, victim: CharacterBody3D)
signal blades_met(first: CharacterBody3D, second: CharacterBody3D, point: Vector3)
var title := Label.new()
var instructions := Label.new()
var button := Button.new()
var running := false
var finished := false
var result_delay := Timer.new()
var started := false
## Online copies only present what the server sends.
var replica := false
const KNOCKOUT_POINTS := 2
const LAST_STANDING_POINTS := 3
@export_range(10.0, 600.0, 1.0) var round_duration := 180.0
var time_left := 0.0
var scores: Array[int] = []
## Seconds each fighter stayed alive. Survivors keep the full duration.
var survival: Array[float] = []
var watch_delay := 0.0
var next_watch: CharacterBody3D
## Online names by slot, shown while watching.
var names := {}
const WATCH_AFTER := 1.6
const PLACES := ["1st", "2nd", "3rd", "4th", "5th", "6th"]
const Feedback = preload("res://scripts/prototypes/knife_step/combat_feedback.gd")
var blade_sound := Feedback.new()
var sparks := CPUParticles3D.new()

class Screen extends CanvasLayer:
	var result := preload("res://scripts/ui/match_result.gd").new()

func _ready() -> void:
	if appearance_seed > 0:
		appearance_rng.seed = appearance_seed
	result_delay.one_shot = true
	result_delay.timeout.connect(show_menu)
	add_child(result_delay)
	add_child(layout)
	add_child(overview)
	var roster := draw_roster()
	for team in participant_count:
		var actor := Actor.new()
		actor.appearance = roster[team]
		actor.team_id = team
		actor.is_player = team == int(get_meta("local_slot", 0))
		add_child(actor)
		actors.append(actor)
		if actor.is_player:
			player = actor
		if team > 0 and not has_meta("online"):
			var controller := Bot.new()
			controller.routes = routes
			add_child(controller)
			bots.append(controller)
		actor.landed.connect(hit)
		actor.close_call.connect(near_miss)
		var sound := preload("res://scripts/prototypes/knife_step/combat_feedback.gd").new()
		actor.add_child(sound)
		actor.swung.connect(func(): sound.play("sweep"))
	reset_match()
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
	instructions.text = tr("Most points wins. You have %d HP.\n1 point per HP taken · 2 per knockout · 3 for the last one standing\nMouse to look · WASD to move · Space to jump\nLeft click · Quick cut (1)     Right click · Heavy cut (2)\nHits from behind deal 1 extra damage.\nShift + WASD to dash. Dash during windup to feint.\nAttack during a dash for a thrust (W),\ncross cut (A/D) or retreat cut (S).") % Actor.MAX_LIFE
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
		show_result()
	elif started:
		sidebar.open()
	else:
		button.grab_focus()

func show_result() -> void:
	var place := Championship.place_of(match_report(), player.team_id)
	if place == 0:
		return
	var score := scores[player.team_id]
	var won := place == 1 and score > 0
	var title_text := tr("VICTORY!") if won else tr("NICE TRY!") if time_left > 0 else tr("TIME'S UP!")
	var standing := tr("Nobody scored") if place == 1 and score == 0 else tr("You finished %s") % tr(PLACES[place - 1])
	result.present(title_text, won, standing + "\n" + tr("Your score: %d") % score)

func draw_roster() -> Array[Catalog.Appearance]:
	return Catalog.varied_roster("knife_step", participant_count, appearance_rng.randi())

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
		reset_match()
		player.camera.make_current()
		match_hud.set_watched(false)
		publish_standings()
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

func reset_match() -> void:
	time_left = round_duration
	scores.resize(actors.size())
	scores.fill(0)
	survival.resize(actors.size())
	survival.fill(round_duration)
	next_watch = null
	for index in actors.size():
		spawn_fighter(index)

func competes(actor: CharacterBody3D) -> bool:
	return not actor.has_meta("vacant")

func competitors() -> Array[CharacterBody3D]:
	return actors.filter(competes)

func living() -> Array[CharacterBody3D]:
	return actors.filter(func(actor: CharacterBody3D): return actor.life > 0)

func vacate(actor: CharacterBody3D) -> void:
	actor.set_meta("vacant", true)
	actor.life = 0
	actor.hide()
	actor.collision_layer = 0
	actor.collision_mask = 0
	actor.process_mode = Node.PROCESS_MODE_DISABLED

func publish_standings() -> void:
	standings_changed.emit(player.life, living().size(), competitors().size())

func hit(source: CharacterBody3D, victim: CharacterBody3D) -> void:
	if not running or victim.life <= 0:
		return
	var taken := mini(victim.life, source.damage_against(victim))
	var life: int = victim.life - taken
	if source != victim:
		scores[source.team_id] += taken + (KNOCKOUT_POINTS if life == 0 else 0)
	if life == 0:
		survival[victim.team_id] = round_duration - time_left
	present_hit(source, victim, life)
	life_taken.emit(source, victim)
	if life == 0 and living().size() <= 1:
		end_match()

## Also used by online copies, with the life sent by the server.
func present_hit(source: CharacterBody3D, victim: CharacterBody3D, life: int) -> void:
	source.confirm_contact()
	victim.react_to_cut(source)
	set_life(victim, life, source)
	if life == 0 and victim == overview.subject:
		next_watch = source

func set_life(victim: CharacterBody3D, life: int, source: CharacterBody3D) -> void:
	if life >= victim.life:
		return
	victim.life = life
	publish_standings()
	if life > 0:
		return
	victim.fall(source)
	if victim == player:
		watch(player)
	if victim == overview.subject:
		next_watch = null
		watch_delay = WATCH_AFTER

func end_match() -> void:
	var standing := living()
	if standing.size() == 1 and competitors().size() > 1:
		scores[standing[0].team_id] += LAST_STANDING_POINTS
	conclude()

func conclude() -> void:
	match_hud.hide()
	finished = true
	running = false
	for actor in actors:
		actor.cut_queued = false
	result_delay.start(1.0)

func match_report() -> Array:
	return competitors().map(func(actor: CharacterBody3D):
		var score := scores[actor.team_id]
		return {"slot": actor.team_id, "order": [score, survival[actor.team_id]], "value": score, "share": 1.0 if score > 0 else 0.0})

func match_state() -> Dictionary:
	return {"time": time_left, "scores": PackedInt32Array(scores), "survival": PackedFloat32Array(survival)}

func apply_match_state(state: Dictionary) -> void:
	time_left = state.time
	scores.assign(state.scores)
	survival.assign(state.survival)

func finish_replica() -> void:
	if not finished:
		conclude()

func _process(delta: float) -> void:
	if not running:
		return
	match_hud.clock.refresh(0.0, time_left, int(round_duration))
	if player.life > 0 or overview.subject == null or overview.subject.life > 0:
		return
	# Leave the fallen fighter for whoever won that fight, or the closest one left.
	watch_delay -= delta
	if watch_delay > 0:
		return
	if next_watch == null or next_watch.life <= 0:
		next_watch = null
		for actor in living():
			if next_watch == null or overview.focus.distance_squared_to(actor.position) < overview.focus.distance_squared_to(next_watch.position):
				next_watch = actor
	if next_watch != null:
		watch(next_watch)

func watch(fighter: CharacterBody3D) -> void:
	overview.watch(fighter)
	match_hud.set_watched(fighter != player, names.get(fighter.team_id, ""))

## The next or the previous fighter still alive, once the local player is out.
func switch_watch(step: int) -> void:
	var alive := living()
	# The first moment stays on the fall, so a late attack does not skip it.
	if not running or player.life > 0 or alive.is_empty() or overview.subject == player:
		return
	var at := alive.find(overview.subject)
	if at < 0 and step < 0:
		at = 0
	var next := alive[posmod(at + step, alive.size())]
	if next != overview.subject:
		watch(next)

func movement() -> Vector2:
	return Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))).limit_length()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and player.life <= 0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_LEFT:
			switch_watch(1)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			switch_watch(-1)
	if has_meta("online"):
		return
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
	if replica:
		return
	if finished and not result_delay.is_stopped():
		# Finish the swing or the jump without fighting on.
		for actor in living():
			actor.advance(delta, Vector2.ZERO, true)
	if not running:
		return
	if not has_meta("online"):
		player.move_input = movement()
	for index in actors.size():
		var fighter := actors[index]
		if fighter.life <= 0:
			continue
		if fighter == player or bots.is_empty():
			fighter.advance(delta, fighter.move_input, true)
		else:
			bots[index - 1].tick(fighter, actors, delta, true)
	resolve_contacts()
	if running:
		time_left = maxf(0, time_left - delta)
		if time_left <= 0:
			end_match()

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
	blades_met.emit(first, second, point)

func near_miss(target: CharacterBody3D, point: Vector3) -> void:
	target.dodge_feedback(point)
	blade_sound.global_position = point
	blade_sound.audio.pitch_scale = 1.48
	blade_sound.play("sweep")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and running and is_processing_unhandled_input() and not has_meta("online"):
		show_menu()

func spawn_fighter(index: int) -> void:
	var actor := actors[index]
	if not competes(actor):
		return
	# Empty online seats leave their place, so the starts stay evenly spread.
	var fighters := competitors()
	var at: Vector3 = SPAWNS[SLOTS[fighters.size()][fighters.find(actor)]]
	actor.show()
	actor.collision_layer = 4
	var focus := Vector3(0, 0, Layout.BRIDGE_Z) if at.y > 0 else Vector3.ZERO
	actor.restart(at, atan2(at.x - focus.x, at.z - focus.z))
