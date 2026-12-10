extends Node3D
## Public, visible attention cycle. Equal watch time for all three directions.

signal attention_changed(phase: int, sector: int)
signal distraction_ending(available_duration: float)

enum Phase { PHONE, TURNING, WATCHING }
const MIN_CUE_DURATION := 0.25
const MAX_CUE_DURATION := 0.4

@export var distraction_min := 2.2
@export var distraction_max := 4.8
@export var timing_seed := 0
@export var warning_duration := 0.85
@export var watch_duration := 1.5
var phone_duration := 3.4
var cue_duration := MAX_CUE_DURATION
var warning_active := false
var timing_rng := RandomNumberGenerator.new()
var phase := Phase.PHONE
var sector := -1
var remaining := 3.4
var next_sector := 0
var completed_scans := 0
var presentation: Node3D

func _ready() -> void:
	if timing_seed == 0:
		timing_rng.randomize()
	else:
		timing_rng.seed = timing_seed

func roll_distraction() -> void:
	var lower := maxf(2.2, minf(distraction_min, distraction_max))
	var upper := maxf(lower, maxf(distraction_min, distraction_max))
	phone_duration = timing_rng.randf_range(lower, upper)
	cue_duration = timing_rng.randf_range(MIN_CUE_DURATION, MAX_CUE_DURATION)
	warning_active = false

func check_distraction_cue() -> void:
	if phase == Phase.PHONE and not warning_active and remaining <= cue_duration:
		warning_active = true
		# Fit presentation to the actual time left after crossing the cue boundary.
		distraction_ending.emit(maxf(0.001, minf(cue_duration, remaining)))

func reset_cycle() -> void:
	phase = Phase.PHONE
	sector = -1
	next_sector = 0
	completed_scans = 0
	roll_distraction()
	remaining = phone_duration
	attention_changed.emit(phase, sector)

func tick(delta: float) -> void:
	remaining -= delta
	check_distraction_cue()
	while remaining <= 0.0:
		match phase:
			Phase.PHONE:
				phase = Phase.TURNING
				sector = next_sector
				remaining += warning_duration
			Phase.TURNING:
				phase = Phase.WATCHING
				remaining += watch_duration
			Phase.WATCHING:
				completed_scans += 1
				next_sector = (next_sector + 1) % 3
				if next_sector == 0:
					phase = Phase.PHONE
					sector = -1
					roll_distraction()
					remaining += phone_duration
				else:
					phase = Phase.TURNING
					sector = next_sector
					remaining += warning_duration
		attention_changed.emit(phase, sector)
		check_distraction_cue()

func watches(candidate_sector: int) -> bool:
	return phase == Phase.WATCHING and sector == candidate_sector
