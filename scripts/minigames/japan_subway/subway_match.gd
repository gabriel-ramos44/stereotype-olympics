extends Node3D
## Composition root and round rules for the independent subway minigame.

const Catalog = preload("res://scripts/characters/character_catalog.gd")
const Participant = preload("res://scripts/minigames/japan_subway/subway_participant.gd")
const Passenger = preload("res://scripts/minigames/japan_subway/subway_passenger.gd")
const Bot = preload("res://scripts/minigames/japan_subway/subway_bot.gd")
const Character = preload("res://scripts/minigames/japan_subway/subway_character.gd")
const PassengerVisual = preload("res://scripts/minigames/japan_subway/subway_passenger_visual.gd")
const Scenery = preload("res://scripts/minigames/japan_subway/subway_scenery.gd")
const View = preload("res://scripts/minigames/japan_subway/subway_camera.gd")
const Hud = preload("res://scripts/minigames/japan_subway/subway_hud.gd")
const PepperSpray = preload("res://scripts/minigames/japan_subway/subway_pepper_spray.gd")

signal round_ended(winning_team: int)
signal time_changed(seconds: int)
signal countdown_changed(remaining: float)

@export_range(1, 6) var participant_count := 6
@export_range(0, 5) var local_slot := 0
@export_range(1, 3) var team_size := 1
@export var bot_seed := 7124
@export_range(2.2, 8.0, 0.1) var distraction_min := 2.2
@export_range(2.2, 8.0, 0.1) var distraction_max := 4.8
@export var distraction_seed := 0
@export_range(10.0, 180.0, 1.0) var round_duration := 45.0
var actors: Array[Participant] = []
var bots: Array[Bot] = []
var player: Participant
var passenger: Passenger
var scenery: Scenery
var camera: View
var hud: Hud
const COUNTDOWN := 3.0
var countdown_left := 0.0
var started := false
var finished := false
var winner_team := -1
var left_pressed := false
var space_pressed := false
var seating_offset := 0
var time_left := 0.0
var last_clock_second := -1
var winning_teams: Array[int] = []
var pepper_effects: PepperSpray
var round_chime := AudioStreamPlayer.new()
@onready var ambience: AudioStreamPlayer = $CarriageAmbience

var appearance_seed := 0
var occupied_seats: Array = []
var appearance_rng := RandomNumberGenerator.new()

func _ready() -> void:
	round_chime.stream = preload("res://assets/standalone-sounds/subway_chime.mp3")
	round_chime.volume_db = -6.0
	add_child(round_chime)
	round_chime.finished.connect(ambience.play)
	participant_count = clampi(participant_count, 1, 6)
	team_size = clampi(team_size, 1, 3)
	local_slot = clampi(local_slot, 0, participant_count - 1)
	scenery = Scenery.new()
	scenery.name = "CarriageBlockout"
	add_child(scenery)
	scenery.mark_local(local_slot, participant_count)
	passenger = Passenger.new()
	passenger.name = "Passenger"
	passenger.position = Scenery.PASSENGER_POSITION
	passenger.distraction_min = distraction_min
	passenger.distraction_max = distraction_max
	passenger.timing_seed = distraction_seed
	add_child(passenger)
	passenger.presentation = PassengerVisual.new()
	passenger.presentation.appearance = Catalog.for_slot("japan_subway", 0, "passenger")
	passenger.add_child(passenger.presentation)
	if appearance_seed != 0:
		appearance_rng.seed = appearance_seed
	var roster := draw_roster()
	for slot in range(participant_count):
		var actor := Participant.new()
		actor.name = "Participant%d" % (slot + 1)
		actor.slot = slot
		actor.sector = slot / 2
		actor.team_id = slot / team_size
		actor.is_player = slot == local_slot
		actor.position = Scenery.SLOTS[slot]
		add_child(actor)
		actors.append(actor)
		set_participant_look(actor,roster[slot])
		actor.state_changed.connect(func(): actor.presentation.set_phone_state(actor.raised))
		if actor.is_player:
			player = actor
		else:
			var bot := Bot.new()
			bot.actor = actor
			bot.passenger = passenger
			bot.rng.seed = bot_seed + slot * 103
			bots.append(bot)
	camera = View.new()
	camera.scenery = scenery
	add_child(camera)
	camera.frame_slot(local_slot)
	hud = Hud.new()
	add_child(hud)
	hud.attach_player(player)
	countdown_changed.connect(hud.show_countdown.bind(player, camera))
	hud.route.attach(actors,local_slot)
	hud.focus_ring.attach(player, passenger.presentation, camera)
	hud.configure_round(round_duration)
	time_changed.connect(hud.refresh_time)
	pepper_effects = PepperSpray.new()
	pepper_effects.name = "PepperSprayEffects"
	pepper_effects.passenger_visual = passenger.presentation
	add_child(pepper_effects)
	pepper_effects.reaction_started.connect(hud.show_alert.bind(passenger.presentation, camera))
	pepper_effects.spray_finished.connect(on_spray_finished)
	for actor in actors:
		actor.caught.connect(on_actor_caught.bind(actor))
	hud.ready_pressed.connect(start_round)
	hud.replay_pressed.connect(start_round)
	passenger.attention_changed.connect(refresh_passenger)
	passenger.distraction_ending.connect(passenger.presentation.warn_before_scan)
	passenger.reset_cycle()

func draw_roster() -> Array[Catalog.Appearance]:
	var looks := Catalog.paired_roster("japan_subway",participant_count,appearance_rng.randi())
	if occupied_seats.is_empty():
		return looks
	# In unfilled network games the two humans may occupy non-adjacent seats.
	var assigned := looks.duplicate()
	var order := occupied_seats.duplicate()
	for slot in participant_count:
		if slot not in order:
			order.append(slot)
	for i in participant_count:
		assigned[order[i]] = looks[i]
	return assigned

func set_participant_look(actor: Participant, look: Catalog.Appearance) -> void:
	if actor.presentation:
		if actor.presentation.appearance == look:
			return
		actor.presentation.free()
	var slot := actor.slot
	actor.presentation = Character.new()
	actor.presentation.appearance = look
	actor.presentation.seated_variant = slot
	actor.presentation.rotation.y = PI * 0.5 if actor.position.x < 0.0 else -PI * 0.5
	var direction: Vector3 = passenger.position - actor.position
	actor.presentation.phone_aim_yaw = wrapf(atan2(direction.x, direction.z) - actor.presentation.rotation.y, -PI, PI)
	actor.add_child(actor.presentation)
	actor.photo_taken.connect(actor.presentation.flash_photo)
	actor.caught.connect(actor.presentation.react)

func start_round() -> void:
	if countdown_left > 0.0:
		return
	round_chime.stop()
	ambience.stop()
	pepper_effects.reset()
	scenery.roll_route_poster()
	if started:
		var roster := draw_roster()
		var first: int = 0 if occupied_seats.is_empty() else occupied_seats[0]
		while roster[first] == actors[first].presentation.appearance:
			roster = draw_roster()
		for actor in actors:
			set_participant_look(actor,roster[actor.slot])
		seating_offset = (seating_offset + 3) % Character.SEATED_VARIANTS.size()
	left_pressed = false
	space_pressed = false
	finished = false
	winner_team = -1
	winning_teams.clear()
	time_left = maxf(0.1, round_duration)
	last_clock_second = -1
	for actor in actors:
		actor.stop()
		actor.reset_round()
		actor.presentation.select_seated_variant((actor.slot + seating_offset) % Character.SEATED_VARIANTS.size())
	for bot in bots:
		bot.last_phase = -1
		bot.last_sector = -2
		bot.last_warning = false
		bot.reaction_left = 0.0
		bot.reset_left = 0.0
		bot.wants_capture = false
	passenger.reset_cycle()
	hud.reset()
	started = false
	publish_time()
	countdown_left = COUNTDOWN
	countdown_changed.emit(countdown_left)

func sync_countdown(remaining: float) -> void:
	if countdown_left <= 0.0:
		return
	countdown_left = clampf(remaining,0.0,countdown_left)
	countdown_changed.emit(countdown_left)
	if countdown_left == 0.0:
		started = true
		round_chime.play()

func _unhandled_input(event: InputEvent) -> void:
	if has_meta("online"):
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		if started:
			start_round()
		return
	if not started or finished or player.eliminated:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		left_pressed = event.pressed
		update_local_capture()
	elif event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		space_pressed = event.pressed
		update_local_capture()

func update_local_capture() -> void:
	if not started or finished or player.eliminated or time_left <= 0.0:
		return
	player.request_capture(left_pressed or space_pressed, passenger.phase == Passenger.Phase.PHONE)
	# Resolve an invalid press in the input event, without waiting for a physics step.
	player.tick(0.0, passenger.watches(player.sector), passenger.phase == Passenger.Phase.PHONE)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and player != null and not has_meta("online"):
		left_pressed = false
		space_pressed = false
		player.cancel_capture()

func _physics_process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if countdown_left > 0.0:
		var rest := countdown_left - maxf(0.0, delta)
		sync_countdown(0.0 if rest < 0.000001 else rest)
		if rest >= 0.0:
			return
		delta = -rest
	if not started or finished:
		return
	# Evaluate each attention boundary, even when a delayed frame spans phases.
	var remaining := minf(maxf(delta, 0.0), time_left)
	var first := true
	while not finished and (first or remaining > 0.0):
		first = false
		if passenger.remaining <= 0.0:
			passenger.tick(0.0)
		var step := minf(remaining, passenger.remaining)
		simulate_step(step)
		remaining = maxf(0.0, remaining - step)

func simulate_step(step: float) -> void:
	var capture_allowed: bool = passenger.phase == Passenger.Phase.PHONE
	time_left = maxf(0.0, time_left - step)
	passenger.tick(step)
	for bot in bots:
		bot.tick(step)
	for actor in actors:
		actor.tick(step, passenger.watches(actor.sector), capture_allowed and passenger.phase == Passenger.Phase.PHONE)
	publish_time()
	check_round_end()

func publish_time() -> void:
	hud.route.update_route(time_left,round_duration)
	var seconds := ceili(time_left)
	if seconds != last_clock_second:
		last_clock_second = seconds
		time_changed.emit(seconds)

func living_actors(team := -1) -> Array[Participant]:
	var living: Array[Participant] = []
	for actor in actors:
		if not actor.eliminated and (team == -1 or actor.team_id == team):
			living.append(actor)
	return living

func has_living_actors(team := -1) -> bool:
	for actor in actors:
		if not actor.eliminated and (team == -1 or actor.team_id == team):
			return true
	return false

func on_actor_caught(actor: Participant) -> void:
	if not started or finished:
		return
	pepper_effects.enqueue(actor)
	if not has_living_actors():
		finish_round()

func on_spray_finished(_slot: int) -> void:
	if not pepper_effects.pending.is_empty():
		return
	if finished:
		passenger.presentation.show_watch_pose()
	elif started:
		refresh_passenger(passenger.phase, passenger.sector)
		if passenger.phase == Passenger.Phase.PHONE and passenger.warning_active:
			passenger.presentation.warn_before_scan(maxf(0.001, passenger.remaining))

func check_round_end() -> void:
	if not finished and (time_left <= 0.0 or not has_living_actors()):
		finish_round()

func refresh_passenger(phase: int, _sector: int) -> void:
	if phase == Passenger.Phase.PHONE:
		passenger.presentation.begin_reading(passenger.warning_duration)
		passenger.presentation.show_reading_face()
	elif phase == Passenger.Phase.TURNING:
		passenger.presentation.begin_scan_turn(scenery.sector_yaw(passenger.sector), passenger.warning_duration)
	elif phase == Passenger.Phase.WATCHING:
		passenger.presentation.show_watch_pose()
		passenger.presentation.set_face(passenger.presentation.appearance.focused_frame)

func finish_round() -> void:
	if finished:
		return
	var totals: Dictionary = {}
	var sizes: Dictionary = {}
	for actor in actors:
		if actor.has_meta("vacant"):
			continue
		totals[actor.team_id] = totals.get(actor.team_id, 0) + actor.photos
		sizes[actor.team_id] = sizes.get(actor.team_id, 0) + 1
	# A caught contestant has lost. Teams remain eligible while an ally survives.
	# Average photos keeps partially filled teams comparable; 3v3 is equivalent to totals.
	var best := -1.0
	for team: int in totals:
		if not has_living_actors(team):
			continue
		var score: float = float(totals[team]) / sizes[team]
		if score > best:
			best = score
			winning_teams.assign([team])
		elif is_equal_approx(score, best):
			winning_teams.append(team)
	winner_team = winning_teams[0] if winning_teams.size() == 1 else -1
	finished = true
	for actor in actors:
		actor.stop()
		if not actor.eliminated and winning_teams.has(actor.team_id):
			actor.presentation.celebrate()
	hud.show_result(player, winning_teams, totals.get(player.team_id, 0), actors.size() == 1, team_size > 1)
	round_ended.emit(winner_team)
