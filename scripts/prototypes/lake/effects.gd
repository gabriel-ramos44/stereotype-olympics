extends Node3D
## Short answers to what happens on the ice. The emitters are made once and take turns. Decides nothing.
const Scenery = preload("res://scripts/prototypes/lake/scenery.gd")
## Where everything is drawn once before the match, below the island.
const HIDDEN := Vector3(0, -4, -2)
## Plates of one large piece that get an effect of their own.
const MOST := 7
var arena: Node3D
var emitters := {}
var turn := {}
var pours: Array[CPUParticles3D] = []
var drips: CPUParticles3D
var silent := DisplayServer.get_name() == "headless"
var sunk := PackedVector2Array()
var split := PackedVector2Array()
var slide_left := 0.0
var bubble_left := 0.0
var wet_feet := {}
var hidden_frames := 3
## Apart from the one that decides the match.
var rng := RandomNumberGenerator.new()

func setup(match_arena: Node3D) -> void:
	arena = match_arena
	if silent:
		return
	arena.bear.surfaced.connect(surface)
	arena.bear.stepped.connect(step)
	var white := paint(Color("d3e6f0"))
	var water := paint(Color("8fd0ee"))
	var vodka := paint(Color("5cc4f0"))
	var glass := paint(Color("49b2ee"))
	var frost := paint(Color("b4d6e6"))
	var blob := puff()
	var drop := SphereMesh.new()
	drop.radius = 0.06
	drop.height = 0.19
	drop.radial_segments = 7
	drop.rings = 4
	var shard := PrismMesh.new()
	shard.size = Vector3(0.13, 0.17, 0.035)
	var chip := BoxMesh.new()
	chip.size = Vector3(0.13, 0.08, 0.1)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.9
	ring.outer_radius = 1.0
	ring.rings = 28
	ring.ring_segments = 4
	var thin := paint(Color("d8f0fa"))
	thin.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	thin.vertex_color_use_as_albedo = true
	make("drops", 12, drop, water, {"amount": 12, "life": 0.6, "speed": Vector2(2.5, 5.5), "spread": 26.0, "gravity": 14.0, "aligned": true, "size": Vector2(0.8, 1.5)})
	make("column", 10, blob, white, {"amount": 6, "life": 0.42, "speed": Vector2(1.2, 3.6), "spread": 16.0, "gravity": 10.0, "size": Vector2(0.45, 0.85)})
	make("ring", 16, ring, thin, {"amount": 1, "life": 0.55, "speed": Vector2.ZERO, "gravity": 0.0, "size": Vector2(0.95, 0.95), "grow": true})
	make("glass", 6, shard, glass, {"amount": 14, "life": 0.55, "speed": Vector2(2.4, 5.0), "spread": 62.0, "gravity": 13.0, "tumble": true, "size": Vector2(0.7, 1.2)})
	make("spill", 6, drop, vodka, {"amount": 14, "life": 0.45, "speed": Vector2(2.0, 4.0), "spread": 66.0, "gravity": 12.0, "aligned": true, "size": Vector2(0.8, 1.4)})
	make("chips", 14, chip, frost, {"amount": 5, "life": 0.45, "speed": Vector2(1.2, 2.8), "spread": 50.0, "gravity": 11.0, "tumble": true, "size": Vector2(0.6, 1.2)})
	make("snow", 14, blob, white, {"amount": 4, "life": 0.38, "speed": Vector2(0.5, 1.7), "spread": 70.0, "gravity": 2.0, "size": Vector2(0.16, 0.36)})
	make("bubbles", 10, blob, white, {"amount": 5, "life": 0.5, "speed": Vector2(0.3, 1.1), "spread": 80.0, "gravity": 2.5, "size": Vector2(0.1, 0.24)})
	for slot in 6:
		pours.append(stream(drop, vodka, 16, 0.32))
	drips = stream(drop, vodka, 22, 0.42)
	drips.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	drips.emission_sphere_radius = 0.25
	drips.scale_amount_max = 1.5
	warm_up()

static func paint(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	material.emission_enabled = true
	material.emission = color * 0.12
	return material

## Lump of four balls, so foam does not look like a single sphere.
func puff() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ball in [[Vector3(0, 0, 0), 0.36], [Vector3(0.28, 0.1, 0.08), 0.25], [Vector3(-0.2, 0.2, -0.14), 0.27], [Vector3(-0.05, -0.16, 0.24), 0.25]]:
		var sphere := SphereMesh.new()
		sphere.radius = ball[1]
		sphere.height = ball[1] * 2.0
		sphere.radial_segments = 9
		sphere.rings = 4
		tool.append_from(sphere, 0, Transform3D(Basis.IDENTITY, ball[0]))
	return tool.commit()

func emitter(mesh: Mesh, material: Material, amount: int, life: float) -> CPUParticles3D:
	var bits := CPUParticles3D.new()
	bits.mesh = mesh
	bits.material_override = material
	bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bits.emitting = false
	bits.amount = amount
	bits.lifetime = life
	bits.direction = Vector3.UP
	bits.visibility_aabb = AABB(Vector3.ONE * -6.0, Vector3.ONE * 12.0)
	# Nothing to draw before the first step: the memory of the particles is still garbage.
	bits.layers = 0
	add_child(bits)
	return bits

func make(label: String, copies: int, mesh: Mesh, material: Material, look: Dictionary) -> void:
	emitters[label] = []
	turn[label] = 0
	var shrink := curve([0.7, 1.0, 0.0])
	var grow := curve([0.2, 0.75, 1.0])
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	for i in copies:
		var bits := emitter(mesh, material, look.amount, look.life)
		bits.one_shot = true
		bits.explosiveness = 0.95
		bits.spread = look.get("spread", 0.0)
		bits.initial_velocity_min = look.speed.x
		bits.initial_velocity_max = look.speed.y
		bits.gravity = Vector3.DOWN * look.gravity
		bits.scale_amount_min = look.size.x
		bits.scale_amount_max = look.size.y
		bits.scale_amount_curve = grow if look.has("grow") else shrink
		if look.has("grow"):
			bits.color_ramp = fade
		bits.particle_flag_align_y = look.has("aligned")
		if look.has("tumble"):
			bits.particle_flag_rotate_y = true
			bits.angle_max = 360.0
			bits.angular_velocity_min = -500.0
			bits.angular_velocity_max = 500.0
		emitters[label].append(bits)

## Steady trickle that stays where it fell.
func stream(mesh: Mesh, material: Material, amount: int, life: float) -> CPUParticles3D:
	var bits := emitter(mesh, material, amount, life)
	bits.local_coords = false
	bits.direction = Vector3.DOWN
	bits.spread = 9.0
	bits.initial_velocity_min = 0.8
	bits.initial_velocity_max = 1.5
	bits.gravity = Vector3.DOWN * 12.0
	bits.scale_amount_min = 0.7
	bits.scale_amount_max = 1.2
	bits.particle_flag_align_y = true
	return bits

func curve(values: Array) -> Curve:
	var made := Curve.new()
	for i in values.size():
		made.add_point(Vector2(float(i) / (values.size() - 1), values[i]))
	return made

## The first use of a shader stops the game for a moment, so that happens here.
func warm_up() -> void:
	for label: String in emitters:
		for bits in emitters[label]:
			play(label, HIDDEN)
	var samples := Node3D.new()
	samples.position = HIDDEN
	add_child(samples)
	samples.add_child(load("res://scripts/prototypes/lake/bear.gd").new())
	samples.add_child(preload("res://scripts/prototypes/lake/props.gd").bottle())
	for bits: CPUParticles3D in pours + [drips]:
		bits.position = HIDDEN
		bits.emitting = true
	get_tree().create_timer(0.4).timeout.connect(samples.queue_free)

func play(label: String, at: Vector3) -> void:
	if silent:
		return
	var list: Array = emitters[label]
	var bits: CPUParticles3D = list[turn[label]]
	turn[label] = (turn[label] + 1) % list.size()
	bits.position = at
	bits.restart()
	bits.emitting = true

## Follows a new island.
func watch(art: Node3D) -> void:
	if silent:
		return
	sunk.clear()
	split.clear()
	wet_feet.clear()
	art.turned.connect(func(at: Vector2, look: int):
		if look >= 3:
			sunk.append(at)
		elif look == 2:
			split.append(at))

func smash(at: Vector3, on_ice: bool) -> void:
	if not on_ice:
		splash(at)
		return
	play("glass", at + Vector3.UP * 0.15)
	play("spill", at + Vector3.UP * 0.1)
	play("ring", at + Vector3.UP * 0.05)

func splash(at: Vector3) -> void:
	at.y = Scenery.WATER
	play("drops", at)
	play("column", at)
	play("ring", at + Vector3.UP * 0.04)

func surface(at: Vector3) -> void:
	splash(at)
	play("drops", at + arena.bear.way * 0.5)
	play("column", at - arena.bear.way * 0.4)

func step(at: Vector3) -> void:
	var plate: Object = arena.ice.plate_at(Vector2(at.x, at.z))
	if plate == null or plate.state == arena.ice.HOLE:
		splash(at)
		return
	play("snow", at + arena.bear.way.cross(Vector3.UP) * 0.5)
	play("chips", at - arena.bear.way.cross(Vector3.UP) * 0.5)

func pushed(at: Vector3) -> void:
	play("snow", at + Vector3.UP * 1.0)

## At most a few plates of a large piece, spread over it.
func spread_over(places: PackedVector2Array, action: Callable) -> void:
	for i in mini(MOST, places.size()):
		var at := places[i * places.size() / mini(MOST, places.size())]
		action.call(Vector3(at.x, Scenery.WATER, at.y))
	places.clear()

func _process(delta: float) -> void:
	if silent:
		return
	if hidden_frames > 0:
		hidden_frames -= 1
		if hidden_frames == 0:
			for item in get_children():
				if item is CPUParticles3D:
					item.layers = 1
	spread_over(sunk, func(at: Vector3):
		play("bubbles", at)
		play("ring", at + Vector3.UP * 0.04))
	spread_over(split, func(at: Vector3): play("chips", at + Vector3.UP * 0.45))
	slide_left -= delta
	bubble_left -= delta
	for slot in pours.size():
		var skater: Node3D = arena.actors[slot] if slot < arena.actors.size() else null
		var pouring: bool = skater != null and skater.pour_held and skater.held != null and arena.phase == arena.Phase.PLAY
		if pouring:
			pours[slot].position = skater.held.global_transform * Vector3(0, 0.64, 0)
		if clockless() and pours[slot].emitting != pouring:
			pours[slot].emitting = pouring
		if skater == null:
			continue
		if slide_left <= 0.0 and skater.active and skater.slide.length() > 1.0:
			play("snow", skater.position + Vector3.UP * 0.08)
		# Whoever falls splashes once, when the feet reach the water.
		if skater.fallen and not wet_feet.has(slot) and skater.position.y < Scenery.WATER + 0.1:
			wet_feet[slot] = true
			splash(skater.position)
	if slide_left <= 0.0:
		slide_left = 0.07
	var bear: Node3D = arena.bear
	var running: bool = bear.visible and bear.model.visible and not bear.wet
	if running:
		drips.position = bear.position + Vector3.UP * (1.35 + bear.model.position.y) - bear.way * 0.85
	if clockless() and drips.emitting != running:
		drips.emitting = running
	# The water boils where the bear is about to come out.
	if arena.phase == arena.Phase.PLAY and arena.bear_at < 0.0 and arena.bear_left < arena.BEAR_WARNING and bubble_left <= 0.0:
		bubble_left = 0.1
		var side: Vector3 = bear.way.cross(Vector3.UP)
		play("bubbles", bear.entrance() + side * rng.randf_range(-0.6, 0.6) + bear.way * rng.randf_range(-0.4, 0.4))

## The trickles drawn by the warm up end before the first round.
func clockless() -> bool:
	return arena.phase != arena.Phase.COUNTDOWN or arena.phase_left < arena.COUNTDOWN - 0.5
