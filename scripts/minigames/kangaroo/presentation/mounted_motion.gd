extends Node3D
## Shared presentation pivot: the seated pose and palm contacts move with the mount.
## This never moves the CharacterBody3D, collision hull or camera.
var actor: CharacterBody3D
var phase := 0.0
var landing := 0.0
var takeoff := 0.0
var movement_weight := 0.0
var animal_rig: Node3D
var rider_visual: Node3D
var rider_lean := 0.0
var lateral_weight := 0.0

func _ready() -> void:
	actor.jumped.connect(on_jump)
	actor.landed.connect(on_land)
	actor.presentation_reset.connect(reset_pose)

func on_jump() -> void:
	takeoff = 1.0

func on_land() -> void:
	landing = 1.0
	takeoff = 0.0

func reset_pose() -> void:
	phase = 0
	landing = 0
	takeoff = 0
	movement_weight = 0
	transform = Transform3D.IDENTITY
	rider_lean = 0
	lateral_weight = 0
	if is_instance_valid(rider_visual):
		rider_visual.animate_rider(0)
	if is_instance_valid(animal_rig):
		animal_rig.reset_motion()

func _physics_process(delta: float) -> void:
	if not actor.active:
		return
	var speed := Vector2(actor.velocity.x, actor.velocity.z).length()
	var grounded: bool = actor.presentation_grounded()
	var weight := clampf(speed / 6.35, 0, 1) if grounded else 0.0
	movement_weight = move_toward(movement_weight, weight, delta * 8)
	# Cadence follows ground speed, capped so high bhop speeds do not vibrate.
	phase = fmod(phase + delta * TAU * clampf(speed / 3.0, 0, 2.8), TAU)
	var stride := sin(phase)
	var local_velocity := Basis(Vector3.UP, -actor.view_yaw) * actor.velocity
	var lateral_target := local_velocity.x / maxf(speed, .01) if grounded else 0.0
	lateral_weight = move_toward(lateral_weight, lateral_target, delta * 6)
	var sideways := absf(lateral_weight)
	landing = maxf(landing - delta / 0.18, 0)
	takeoff = maxf(takeoff - delta / 0.14, 0)
	var flight := clampf((1 - actor.velocity.y / 7.67) * 0.5, 0, 1)
	var air_pitch := -0.18 - sin(flight * PI) * 0.22 if not grounded else 0.0
	var target_pitch := air_pitch - movement_weight * (0.17 + stride * 0.09) * (1 - sideways) - takeoff * 0.12 + landing * 0.09
	rotation.x = lerpf(rotation.x, target_pitch, 1.0 - exp(-20 * delta))
	rotation.z = lerpf(rotation.z, -lateral_weight * movement_weight * (.09 + stride * .035), 1 - exp(-14 * delta))
	# Smooth compression is shared, so neither rider nor hands detach on impact.
	var compression := landing * 0.10
	var stretch := takeoff * 0.035
	var target_scale := Vector3(1 + compression * 0.25, 1 - compression + stretch, 1 + compression * 0.25)
	scale = scale.lerp(target_scale, 1 - exp(-32 * delta))
	position.y = (1.0 + stride) * 0.055 * movement_weight
	if is_instance_valid(animal_rig):
		animal_rig.animate_pose(phase, movement_weight, not grounded, clampf(actor.velocity.y / 7.67, -1, 1), landing, delta, lateral_weight)
	var lean := movement_weight * (0.13 + stride * 0.09) * (1 - sideways) + takeoff * 0.24 + landing * 0.28
	if not grounded:
		lean += 0.12 + maxf(actor.velocity.y / 7.67, 0) * 0.12
	rider_lean = lerpf(rider_lean, lean, 1 - exp(-14 * delta))
	if is_instance_valid(rider_visual):
		rider_visual.animate_rider(rider_lean)

