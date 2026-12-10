extends Node3D
## Queues caught contestants and orchestrates presentation without changing rules.

signal burst_started(slot: int, origin: Vector3, face: Vector3)
signal spray_finished(slot: int)
const Burst = preload("res://scripts/minigames/japan_subway/subway_spray_burst.gd")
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
		burst_started.emit(active_target.slot, origin, face)
	if burst != null:
		var stream_time := elapsed - AIM_TIME - RAISE_TIME
		burst.update_stream(passenger_visual.pepper_nozzle.global_position, face, stream_time, BURST_TIME)
		burst.visible = stream_time <= BURST_TIME + Burst.TAIL_TIME
		if stream_time >= BURST_TIME:
			active_target.presentation.faint()
	if elapsed >= TOTAL_TIME:
		var slot: int = active_target.slot
		clear_burst()
		active_target = null
		passenger_visual.end_pepper_spray()
		spray_finished.emit(slot)
		begin_next()

func clear_burst() -> void:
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
