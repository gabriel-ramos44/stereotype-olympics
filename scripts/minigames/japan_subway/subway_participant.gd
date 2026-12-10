extends Node3D
## Fixed-position contestant. Executes capture requests; never makes AI decisions.

signal state_changed
signal capture_changed(amount: float)
signal photo_taken
signal caught

var is_player := false
var team_id := 0
var slot := 0
var sector := 0
var photos := 0
var capture_time := 1.5
var progress := 0.0
var eliminated := false
var raised := false
var needs_release := false
var requested := false
var stopped := false
var presentation: Node3D

func request_capture(pressed: bool) -> void:
	if stopped or eliminated:
		return
	requested = pressed
	if not pressed:
		needs_release = false
		set_raised(false)
		set_progress(0.0)

func tick(delta: float, watched: bool, capture_allowed := true) -> void:
	if stopped:
		return
	if not requested or needs_release:
		return
	# A wrong-time attempt is a flagrant, never a paused capture.
	# This also wins over capture completion on the same simulation step.
	if watched or not capture_allowed:
		eliminated = true
		needs_release = true
		stop()
		caught.emit()
		state_changed.emit()
		return
	set_raised(true)
	set_progress(minf(capture_time, progress + delta))
	if progress >= capture_time:
		photos += 1
		needs_release = true
		set_raised(false)
		set_progress(0.0)
		photo_taken.emit()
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
	requested = false
	set_raised(false)
	set_progress(0.0)

func reset_round() -> void:
	photos = 0
	eliminated = false
	stopped = false
	requested = false
	needs_release = false
	set_raised(false)
	set_progress(0.0)
	state_changed.emit()
