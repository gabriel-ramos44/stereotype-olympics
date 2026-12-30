extends Node3D
## Queues caught contestants and orchestrates presentation without changing rules.

signal reaction_started(target: Node3D)
signal burst_started(slot: int, origin: Vector3, face: Vector3)
signal spray_finished(slot: int)
const Burst = preload("res://scripts/minigames/japan_subway/subway_spray_burst.gd")
const SPRAY_SOUNDS = [
	preload("res://assets/standalone-sounds/spray/spray.mp3"),
	preload("res://assets/standalone-sounds/spray/spray2.mp3"),
	preload("res://assets/standalone-sounds/spray/spray3.mp3"),
]
# Skip the leading silence measured in the supplied clips; preserve the source files.
const SOUND_OFFSETS := [0.08, 0.25, 0.30]
# Match the RMS of the actual discharge excerpts to approximately -24 dBFS.
const SOUND_GAIN_DB := [0.0, -5.5, 5.5]
const AIM_TIME := 0.30
const RAISE_TIME := 0.16
const BURST_TIME := 0.35
const TOTAL_TIME := AIM_TIME + RAISE_TIME + BURST_TIME + Burst.TAIL_TIME
var passenger_visual: Node3D
var pending: Array[Node3D] = []
var active_target: Node3D
var handled: Dictionary = {}
var elapsed := 0.0
var holding := false
var burst: Node3D
var spray_audio: AudioStreamPlayer3D
var sound_rng := RandomNumberGenerator.new()
var sound_bag: Array[int] = []
var last_sound := -1
var sound_gain_db := 0.0

func _ready() -> void:
	sound_rng.randomize()
	spray_audio = AudioStreamPlayer3D.new()
	spray_audio.name = "PepperSprayAudio"
	# Keep stereo positioning without making the isometric camera muffle the hiss.
	spray_audio.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	spray_audio.attenuation_filter_db = 0.0
	spray_audio.max_db = 6.0
	add_child(spray_audio)

func play_spray_sound(origin: Vector3) -> void:
	if sound_bag.is_empty():
		for index in range(SPRAY_SOUNDS.size()):
			sound_bag.append(index)
		for index in range(sound_bag.size() - 1, 0, -1):
			var other := sound_rng.randi_range(0, index)
			var saved := sound_bag[index]
			sound_bag[index] = sound_bag[other]
			sound_bag[other] = saved
		if sound_bag.back() == last_sound:
			var saved := sound_bag[0]
			sound_bag[0] = sound_bag.back()
			sound_bag[sound_bag.size() - 1] = saved
	last_sound = sound_bag.pop_back()
	spray_audio.stream = SPRAY_SOUNDS[last_sound]
	spray_audio.global_position = origin
	sound_gain_db = SOUND_GAIN_DB[last_sound]
	spray_audio.volume_db = sound_gain_db
	spray_audio.play(SOUND_OFFSETS[last_sound])

func enqueue(actor: Node3D) -> void:
	if not actor.eliminated or handled.has(actor.get_instance_id()):
		return
	handled[actor.get_instance_id()] = true
	if actor.is_player:
		pending.push_front(actor)
	else:
		pending.append(actor)
	if active_target == null:
		begin_next()

func begin_next() -> void:
	if pending.is_empty():
		return
	active_target = pending.pop_front()
	elapsed = 0.0
	holding = false
	passenger_visual.begin_pepper_spray(active_target.presentation.face_position(), AIM_TIME)
	reaction_started.emit(active_target.presentation)

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if not is_instance_valid(active_target):
		return
	elapsed += maxf(delta, 0.0)
	var face: Vector3 = active_target.presentation.face_position()
	if elapsed >= AIM_TIME and not holding:
		holding = true
		passenger_visual.hold_pepper_spray()
	if holding:
		passenger_visual.aim_pepper_nozzle(face)
	if elapsed >= AIM_TIME + RAISE_TIME and burst == null:
		burst = Burst.new()
		add_child(burst)
		active_target.presentation.react()
		var origin: Vector3 = passenger_visual.pepper_nozzle.global_position
		burst.update_stream(origin, face, 0.0, BURST_TIME)
		play_spray_sound(origin)
		burst_started.emit(active_target.slot, origin, face)
	if burst != null:
		var stream_time := elapsed - AIM_TIME - RAISE_TIME
		burst.update_stream(passenger_visual.pepper_nozzle.global_position, face, stream_time, BURST_TIME)
		burst.visible = stream_time <= BURST_TIME + Burst.TAIL_TIME
		if stream_time >= BURST_TIME:
			active_target.presentation.faint()
			# Fade the supplied longer clips instead of extending the visual discharge.
			var fade := clampf((stream_time - BURST_TIME) / 0.10, 0.0, 1.0)
			spray_audio.volume_db = sound_gain_db - 32.0 * fade
			if fade >= 1.0:
				spray_audio.stop()
	if elapsed >= TOTAL_TIME:
		var slot: int = active_target.slot
		clear_burst()
		active_target = null
		passenger_visual.end_pepper_spray()
		spray_finished.emit(slot)
		begin_next()

func clear_burst() -> void:
	spray_audio.stop()
	if is_instance_valid(burst):
		burst.hide()
		burst.queue_free()
	burst = null

func reset() -> void:
	pending.clear()
	handled.clear()
	active_target = null
	clear_burst()
	passenger_visual.end_pepper_spray()
