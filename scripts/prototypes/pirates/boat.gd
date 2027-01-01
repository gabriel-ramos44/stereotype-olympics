extends Node3D
## One motorboat. Players and bots fill the same commands; the arena advances it.
const Bay = preload("res://scripts/prototypes/pirates/bay.gd")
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
const RELOAD := 1.1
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

var last_at := Vector3.ZERO
var last_yaw := 0.0
var body := Node3D.new()
var cannon := Node3D.new()
var wake := CPUParticles3D.new()
var tag := Label3D.new()
var lean := 0.0

func setup(index: int, color: Color) -> void:
	slot = index
	add_child(body)
	var hull := MeshInstance3D.new()
	hull.mesh = hull_mesh()
	hull.material_override = Bay.paint(color)
	hull.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	body.add_child(hull)
	box(Vector3(1.7, 0.12, 3.4), Vector3(0, 0.74, 0.5), Color("8a5a38"))
	box(Vector3(0.7, 0.9, 0.6), Vector3(0, 0.85, 2.5), Color("2c3440"))
	var sailor := CapsuleMesh.new()
	sailor.radius = 0.38
	sailor.height = 1.6
	part(body, sailor, Vector3(0, 1.5, 0.9), color.darkened(0.25))
	cannon.position = Vector3(0, 1.25, -0.9)
	body.add_child(cannon)
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.2
	barrel.bottom_radius = 0.3
	barrel.height = 1.7
	part(cannon, barrel, Vector3(0, 0, -0.55), Color("2c3440")).rotation.x = -PI * 0.5
	tag.font = Sports.DISPLAY
	tag.font_size = 96
	tag.outline_size = 28
	tag.pixel_size = 0.013
	tag.modulate = color.lightened(0.25)
	tag.outline_modulate = Sports.FESTIVAL_INK
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(tag)
	wake.amount = 34
	wake.lifetime = 1.3
	wake.local_coords = false
	wake.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wake.emission_box_extents = Vector3(0.7, 0, 0.2)
	wake.gravity = Vector3.ZERO
	wake.spread = 180.0
	wake.flatness = 1.0
	wake.initial_velocity_min = 0.3
	wake.initial_velocity_max = 1.0
	wake.scale_amount_min = 0.6
	wake.scale_amount_max = 1.3
	wake.color_ramp = Gradient.new()
	wake.color_ramp.colors = PackedColorArray([Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	var foam := PlaneMesh.new()
	foam.size = Vector2.ONE
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	white.vertex_color_use_as_albedo = true
	foam.material = white
	wake.mesh = foam
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.position = Vector3(0, 0.35, 2.7)
	add_child(wake)

func part(parent: Node3D, mesh: Mesh, where: Vector3, color: Color) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = where
	item.material_override = Bay.paint(color)
	parent.add_child(item)
	return item

func box(size: Vector3, where: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	part(body, mesh, where, color)

static func hull_mesh() -> ArrayMesh:
	var outline := [Vector2(0, -3.0), Vector2(0.75, -1.9), Vector2(1.1, -0.5), Vector2(1.1, 2.4), Vector2(-1.1, 2.4), Vector2(-1.1, -0.5), Vector2(-0.75, -1.9)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var top := outline.map(func(p: Vector2): return Vector3(p.x, 0.72 + maxf(0.0, -p.y - 0.5) * 0.16, p.y))
	var low := outline.map(func(p: Vector2): return Vector3(p.x * 0.7, -0.5, p.y * 0.8))
	for i in outline.size():
		var next := (i + 1) % outline.size()
		for corner in [top[i], top[next], low[next], top[i], low[next], low[i], Vector3(0, 0.6, 0.2), top[next], top[i]]:
			tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()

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
	var bow := Bay.height(position + ahead * 2.2, clock)
	var stern := Bay.height(position - ahead * 2.2, clock)
	var tilt := Bay.height(position + right, clock) - Bay.height(position - right, clock)
	var speed := velocity.dot(forward()) / TOP_SPEED
	lean = lerpf(lean, spin * speed * 0.2, 1.0 - exp(-6.0 * delta))
	body.position.y = (bow + stern) * 0.5
	body.rotation = Vector3(atan2(bow - stern, 4.4) + 0.09 * maxf(0.0, speed), 0, atan2(tilt, 2.0) + lean)
	if not afloat():
		body.position.y -= 2.2 * minf(1.6, 3.0 - sunk)
		body.rotation.x += 0.5 * minf(1.0, 3.0 - sunk)
	body.visible = protected <= 0.0 or fmod(protected, 0.24) < 0.15
	wake.emitting = afloat() and velocity.length() > 3.0
	tag.position.y = 3.4
	var direction := aim - (position + Vector3.UP * 1.4)
	if direction.length() > 1.0:
		cannon.global_basis = Basis.looking_at(direction.normalized() + Vector3.UP * 0.12)
