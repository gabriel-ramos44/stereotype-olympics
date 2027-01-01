extends Node3D
## One motorboat. Players and bots fill the same commands; the arena advances it.
const Bay = preload("res://scripts/prototypes/pirates/bay.gd")
const Scenery = preload("res://scripts/prototypes/pirates/scenery.gd")
const Sports = preload("res://scripts/ui/sports_theme.gd")
const TOP_SPEED := 16.0
const REVERSE_SPEED := 6.0
const ACCELERATION := 11.0
const BRAKING := 16.0
const DRAG := 4.0
## Lower values slide longer after a turn.
const GRIP := 2.6
const TURN := 1.9
const HEALTH := 3
## Three circles along the hull are enough for rocks and other boats.
const SPOTS := [-1.8, 0.0, 1.6]
const WIDTH := 1.15
const HULL := AABB(Vector3(-1.55, -0.6, -3.3), Vector3(3.1, 2.6, 6.2))

var slot := 0
var throttle := 0.0
var steer := 0.0
var aim := Vector3.ZERO
var trigger := false

var at := Vector3.ZERO
var yaw := 0.0
var velocity := Vector3.ZERO
var spin := 0.0
var health := HEALTH
var gold := 0
var sinks := 0
var reload := 0.0
## Seconds until it returns. Zero while afloat.
var sunk := 0.0
var protected := 0.0

var bay: Bay
var last_at := Vector3.ZERO
var last_yaw := 0.0
var body := Node3D.new()
var cannon := Node3D.new()
var barrel := MeshInstance3D.new()
var wake := CPUParticles3D.new()
var tag := Label3D.new()
var collar := MeshInstance3D.new()
var lean := 0.0
var recoil := 0.0

func setup(index: int, color: Color, waters: Bay, foam: Material) -> void:
	slot = index
	bay = waters
	add_child(body)
	# Stronger than the HUD colour, which the warm light would wash out.
	color = Color.from_hsv(color.h, minf(1.0, color.s * 1.32), color.v * 0.95)
	var paint := Scenery.painted(color)
	var hull := MeshInstance3D.new()
	hull.mesh = preload("res://assets/environment/pirate_bay/boat.res")
	hull.material_override = paint
	body.add_child(hull)
	# Placeholder until the characters are ready.
	var sailor := MeshInstance3D.new()
	var shape := CapsuleMesh.new()
	shape.radius = 0.38
	shape.height = 1.6
	sailor.mesh = shape
	sailor.position = Vector3(0, 1.3, 1.0)
	sailor.material_override = Scenery.paint(color.darkened(0.25))
	body.add_child(sailor)
	cannon.position = Vector3(0, 1.38, -0.95)
	body.add_child(cannon)
	barrel.mesh = preload("res://assets/environment/pirate_bay/cannon.res")
	barrel.material_override = paint
	cannon.add_child(barrel)
	tag.font = Sports.DISPLAY
	tag.font_size = 96
	tag.outline_size = 28
	tag.pixel_size = 0.013
	tag.modulate = color.lightened(0.25)
	tag.outline_modulate = Sports.FESTIVAL_INK
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(tag)
	wake.amount = 26
	wake.lifetime = 1.7
	wake.local_coords = false
	wake.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wake.emission_box_extents = Vector3(0.6, 0, 0.2)
	wake.gravity = Vector3.ZERO
	wake.spread = 180.0
	wake.flatness = 1.0
	wake.initial_velocity_min = 0.2
	wake.initial_velocity_max = 0.8
	wake.particle_flag_rotate_y = true
	wake.angle_max = 360.0
	wake.scale_amount_min = 1.5
	wake.scale_amount_max = 2.3
	wake.scale_amount_curve = Curve.new()
	wake.scale_amount_curve.add_point(Vector2(0, 0.55))
	wake.scale_amount_curve.add_point(Vector2(1, 1.25))
	wake.color_ramp = Gradient.new()
	wake.color_ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var patch := PlaneMesh.new()
	patch.size = Vector2.ONE
	wake.mesh = patch
	wake.material_override = foam
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.position = Vector3(0, 0.2, 2.9)
	add_child(wake)
	# Foam where the hull cuts the water.
	var around := PlaneMesh.new()
	around.size = Vector2(4.0, 8.2)
	around.subdivide_width = 4
	around.subdivide_depth = 8
	collar.mesh = around
	collar.material_override = foam
	collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	collar.position = Vector3(0, 0, -0.2)
	add_child(collar)

func place(where: Vector3, heading: float) -> void:
	at = where
	yaw = heading
	last_at = at
	last_yaw = yaw
	velocity = Vector3.ZERO
	spin = 0.0
	health = HEALTH
	sunk = 0.0
	reload = 0.0
	wake.restart()

func afloat() -> bool:
	return sunk <= 0.0

func forward() -> Vector3:
	return Vector3(-sin(yaw), 0, -cos(yaw))

func spots() -> Array:
	return SPOTS.map(func(along: float): return at - forward() * along)

func muzzle() -> Vector3:
	return at + Vector3.UP * 1.45 + forward() * 0.9

func tick(delta: float) -> void:
	last_at = at
	last_yaw = yaw
	reload = maxf(0.0, reload - delta)
	protected = maxf(0.0, protected - delta)
	var ahead := forward()
	var right := Vector3(-ahead.z, 0, ahead.x)
	var along := velocity.dot(ahead)
	var side := velocity.dot(right) * exp(-GRIP * delta)
	var goal := throttle * (TOP_SPEED if throttle > 0.0 else REVERSE_SPEED)
	var rate := DRAG
	if throttle != 0.0 and absf(along) < absf(goal) or along * throttle < 0.0:
		rate = BRAKING if along * throttle < 0.0 else ACCELERATION
	along = move_toward(along, goal, rate * delta)
	velocity = ahead * along + right * side
	# It still turns a little when stopped, so nobody stays stuck against a rock.
	var bite := clampf(absf(along) / 6.0, 0.3, 1.0) * (-1.0 if along < -0.5 else 1.0)
	spin = lerpf(spin, -steer * TURN * bite, 1.0 - exp(-5.0 * delta))
	yaw += spin * delta
	at += velocity * delta

## Where a segment meets the hull, or null.
func hull_hit(from: Vector3, to: Vector3) -> Variant:
	var local: Variant = HULL.intersects_segment((from - at).rotated(Vector3.UP, -yaw), (to - at).rotated(Vector3.UP, -yaw))
	return local.rotated(Vector3.UP, yaw) + at if local != null else null

## Between two physics steps. The waves are only seen here.
func present(part_of_step: float, clock: float, delta: float) -> void:
	position = last_at.lerp(at, part_of_step)
	rotation.y = lerp_angle(last_yaw, yaw, part_of_step)
	var ahead := Vector3(-sin(rotation.y), 0, -cos(rotation.y))
	var right := Vector3(-ahead.z, 0, ahead.x)
	var bow := bay.height(position + ahead * 2.2, clock)
	var stern := bay.height(position - ahead * 2.2, clock)
	var tilt := bay.height(position + right, clock) - bay.height(position - right, clock)
	var speed := velocity.dot(forward()) / TOP_SPEED
	lean = lerpf(lean, spin * speed * 0.2, 1.0 - exp(-6.0 * delta))
	body.position.y = (bow + stern) * 0.5
	body.rotation = Vector3(atan2(bow - stern, 4.4) + 0.09 * maxf(0.0, speed), 0, atan2(tilt, 2.0) + lean)
	if not afloat():
		body.position.y -= 2.2 * minf(1.6, 3.0 - sunk)
		body.rotation.x += 0.5 * minf(1.0, 3.0 - sunk)
	body.visible = protected <= 0.0 or fmod(protected, 0.24) < 0.15
	collar.visible = afloat()
	wake.emitting = afloat() and velocity.length() > 3.0
	tag.position.y = 3.4
	var direction := aim - (position + Vector3.UP * 1.4)
	if direction.length() > 1.0:
		cannon.global_basis = Basis.looking_at(direction.normalized() + Vector3.UP * 0.06)
	recoil = move_toward(recoil, 0.0, delta * 1.9)
	barrel.position.z = recoil
