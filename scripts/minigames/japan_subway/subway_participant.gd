extends Node3D
## Fixed-position contestant. Executes capture requests; never makes AI decisions.

signal state_changed
signal capture_changed(amount: float)
signal photo_taken
signal focus_missed
signal caught

# Allowed distance from 1.0 in the focus curve, shared with the visible target band.
const FOCUS_TOLERANCE := 0.08

var is_player := false
var team_id := 0
var slot := 0
var sector := 0
var photos := 0
var capture_time := 1.5
var progress := 0.0
var eliminated := false
var raised := false
var requested := false
var stopped := false
var presentation: Node3D

func request_capture(pressed: bool, capture_allowed := true) -> void:
	if stopped or eliminated:
		return
	if pressed == requested:
		return
	if not capture_allowed:
		catch_attempt()
		return
	var success := not pressed and in_focus()
	requested = pressed
	set_raised(pressed)
	set_progress(0.0)
	if not pressed:
		if success:
			photos += 1
			photo_taken.emit()
		else:
			focus_missed.emit()
		state_changed.emit()

func in_focus() -> bool:
	return raised and absf(focus_amount() - 1.0) <= FOCUS_TOLERANCE + 0.00001

func focus_amount() -> float:
	# The same quadratic curve drives ring movement and the release judgement.
	var elapsed := progress / capture_time
	return elapsed * elapsed

func tick(delta: float, watched: bool, capture_allowed := true) -> void:
	if stopped:
		return
	if not requested:
		return
	# A wrong-time attempt is a flagrant, never a paused capture.
	# Holding through the unsafe boundary is caught regardless of focus alignment.
	if watched or not capture_allowed:
		catch_attempt()
		return
	set_raised(true)
	# Holding past focus never saves a photo or repeats the opportunity.
	set_progress(minf(capture_time + 0.5, progress + maxf(delta, 0.0)))

func catch_attempt() -> void:
	eliminated = true
	stop()
	caught.emit()
	state_changed.emit()

func set_raised(value: bool) -> void:
	if raised != value:
		raised = value
		state_changed.emit()

func set_progress(value: float) -> void:
	if progress != value:
		progress = value
		capture_changed.emit(progress / capture_time)

func stop() -> void:
	stopped = true
	cancel_capture()

func cancel_capture() -> void:
	requested = false
	set_raised(false)
	set_progress(0.0)

func reset_round() -> void:
	photos = 0
	eliminated = false
	stopped = false
	requested = false
	set_raised(false)
	set_progress(0.0)
	state_changed.emit()
