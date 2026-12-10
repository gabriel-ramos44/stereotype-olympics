extends RefCounted
## Reads current visible cues only; reaction delay and occasional mistakes are local.

var actor: Node3D
var passenger: Node3D
var rng := RandomNumberGenerator.new()
var reaction_left := 0.0
var wants_capture := false
var last_phase := -1
var last_sector := -2
var last_warning := false
var reset_left := 0.0

func tick(delta: float) -> void:
	if actor.stopped or actor.eliminated:
		return
	if actor.raised and actor.progress >= actor.capture_time:
		actor.request_capture(false, passenger.phase == passenger.Phase.PHONE)
		reset_left = rng.randf_range(0.3, 0.85)
		return
	if reset_left > 0.0:
		reset_left -= delta
		return
	if passenger.phase != last_phase or passenger.sector != last_sector or passenger.warning_active != last_warning:
		last_phase = passenger.phase
		last_sector = passenger.sector
		last_warning = passenger.warning_active
		var danger: bool = passenger.phase != passenger.Phase.PHONE or passenger.warning_active
		wants_capture = not danger or rng.randf() < 0.13
		reaction_left = rng.randf_range(0.2, 0.7)
	if reaction_left > 0.0:
		reaction_left -= delta
		return
	actor.request_capture(wants_capture, passenger.phase == passenger.Phase.PHONE)
