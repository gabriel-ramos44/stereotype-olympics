extends Node3D
## Short answers to what happens on the floor. Every burst shares its meshes, materials and curves.
const Kit = preload("res://scripts/prototypes/factory/kit.gd")
const SCRAP := Color("5a4638")
const SPARK := Color("ffc04a")
const PAPER := Color("fff1d8")
const DUST := Color("fff6e6")
static var _flat: StandardMaterial3D
static var _shaded: StandardMaterial3D
static var _shapes: Dictionary[String, Mesh] = {}
static var _shrink: Curve
static var _grow: Curve
static var _fade: Gradient
var silent := DisplayServer.get_name() == "headless"

func _init() -> void:
	if _flat:
		return
	_shaded = StandardMaterial3D.new()
	_shaded.vertex_color_use_as_albedo = true
	_shaded.vertex_color_is_srgb = true
	_shaded.roughness = 0.9
	_flat = _shaded.duplicate()
	_flat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var bit := BoxMesh.new()
	bit.size = Vector3(0.15, 0.05, 0.11)
	bit.material = _shaded
	var chunk := BoxMesh.new()
	chunk.size = Vector3.ONE * 0.14
	chunk.material = _shaded
	var spark := BoxMesh.new()
	spark.size = Vector3(0.05, 0.20, 0.05)
	spark.material = _flat
	var puff := SphereMesh.new()
	puff.radius = 0.2
	puff.height = 0.4
	puff.radial_segments = 10
	puff.rings = 5
	puff.material = _flat
	var ring := TorusMesh.new()
	ring.inner_radius = 0.86
	ring.outer_radius = 1.0
	ring.rings = 32
	ring.ring_segments = 4
	ring.material = _flat
	_shapes.assign({"bit": bit, "chunk": chunk, "spark": spark, "puff": puff, "ring": ring})
	_shrink = Curve.new()
	_shrink.add_point(Vector2(0, 1))
	_shrink.add_point(Vector2(0.6, 0.9))
	_shrink.add_point(Vector2(1, 0))
	_grow = Curve.new()
	_grow.add_point(Vector2(0, 0.35))
	_grow.add_point(Vector2(0.4, 0.85))
	_grow.add_point(Vector2(1, 1))
	_fade = Gradient.new()
	_fade.offsets = PackedFloat32Array([0, 0.45, 1])
	_fade.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])

func burst(shape: String, at: Vector3, color: Color, amount: int, speed: float, time := 0.55) -> CPUParticles3D:
	var bits := CPUParticles3D.new()
	bits.emitting = false
	bits.one_shot = true
	bits.explosiveness = 1.0
	bits.amount = amount
	bits.lifetime = time
	bits.mesh = _shapes[shape]
	bits.color = color
	bits.direction = Vector3.UP
	bits.spread = 62.0
	bits.initial_velocity_min = speed * 0.5
	bits.initial_velocity_max = speed
	bits.angular_velocity_min = -540.0
	bits.angular_velocity_max = 540.0
	bits.scale_amount_curve = _shrink
	bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bits.position = at
	add_child(bits)
	bits.finished.connect(bits.queue_free)
	bits.emitting = true
	return bits

func ring(at: Vector3, color: Color, radius: float, time := 0.4) -> void:
	var wave := burst("ring", at, color, 1, 0.0, time)
	wave.gravity = Vector3.ZERO
	wave.angular_velocity_min = 0.0
	wave.angular_velocity_max = 0.0
	wave.scale_amount_min = radius
	wave.scale_amount_max = radius
	wave.scale_amount_curve = _grow
	wave.color_ramp = _fade

func boxed(at: Vector3) -> void:
	if silent:
		return
	burst("bit", at, Kit.CARDBOARD, 8, 3.4)
	burst("bit", at, PAPER, 8, 3.9)
	ring(at + Vector3.DOWN * 0.4, PAPER, 1.15)

func jammed(at: Vector3) -> void:
	if silent:
		return
	burst("chunk", at, SCRAP, 10, 4.0, 0.65)
	burst("spark", at, SPARK, 14, 5.2, 0.45)
	ring(at, Color("ff5a3c"), 1.1, 0.35)

## Junk that hits a protected or already jammed machine.
func bounced(at: Vector3) -> void:
	if silent:
		return
	burst("chunk", at, SCRAP, 6, 3.0)

func cleared(at: Vector3) -> void:
	if silent:
		return
	burst("chunk", at, SCRAP, 8, 4.4, 0.6)
	ring(at, Color("8fe0ff"), 1.25, 0.45)

func loaded(at: Vector3, color: Color) -> void:
	if silent:
		return
	burst("bit", at + Vector3.UP * 0.3, color, 10, 3.6)
	ring(at + Vector3.UP * 0.05, color.lightened(0.25), 0.9, 0.35)

func dust(at: Vector3) -> void:
	if silent:
		return
	var cloud := burst("puff", at + Vector3.UP * 0.08, DUST, 10, 4.2, 0.55)
	cloud.spread = 88.0
	cloud.gravity = Vector3(0, 0.6, 0)
	cloud.damping_min = 2.5
	cloud.damping_max = 4.0
	cloud.color_ramp = _fade
	ring(at + Vector3.UP * 0.05, DUST, 0.75, 0.35)
