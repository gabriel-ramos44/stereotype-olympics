extends Node3D
## Splashes, smoke, planks and coins of the match. The emitters are made once and take turns. Decides nothing.
const Scenery = preload("res://scripts/prototypes/pirates/scenery.gd")
var emitters := {}
var turn := {}
var silent := DisplayServer.get_name() == "headless"

func setup(foam: Material) -> void:
	if silent:
		return
	var blob := puff()
	var patch := PlaneMesh.new()
	patch.size = Vector2.ONE
	patch.subdivide_width = 3
	patch.subdivide_depth = 3
	var plank := BoxMesh.new()
	plank.size = Vector3(0.13, 0.07, 0.55)
	var chip := BoxMesh.new()
	chip.size = Vector3(0.3, 0.24, 0.36)
	var drop := SphereMesh.new()
	drop.radius = 0.13
	drop.height = 0.42
	drop.radial_segments = 7
	drop.rings = 4
	var white := Scenery.paint(Color("e3f1f2"))
	var smoke := Scenery.paint(Color("b9afa3"))
	var soot := Scenery.paint(Color("5a5350"))
	var flame := Scenery.paint(Color("ffb037"))
	flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var wood := Scenery.paint(Color("a8713f"))
	var stone := Scenery.paint(Color("a8714a"))
	# Bits beside the camera thin out instead of covering the boat and the aim.
	for paint: StandardMaterial3D in [smoke, soot, flame, wood, stone]:
		paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
		paint.distance_fade_min_distance = 3.0
		paint.distance_fade_max_distance = 10.0
	make("drops", 8, drop, white, {"amount": 16, "life": 0.75, "speed": Vector2(4, 9), "spread": 24.0, "gravity": 17.0, "aligned": true})
	make("column", 8, blob, white, {"amount": 7, "life": 0.5, "speed": Vector2(2, 6), "spread": 12.0, "gravity": 13.0, "size": Vector2(0.5, 0.9)})
	make("patch", 10, patch, foam, {"amount": 4, "life": 1.5, "speed": Vector2(0.2, 1.0), "flat": true, "gravity": 0.0, "size": Vector2(2.4, 3.8), "grow": true})
	make("smoke", 8, blob, smoke, {"amount": 9, "life": 0.45, "speed": Vector2(2.0, 9.0), "spread": 18.0, "gravity": -1.5, "size": Vector2(0.25, 0.6), "aimed": true})
	make("flash", 8, blob, flame, {"amount": 5, "life": 0.12, "speed": Vector2(2, 11), "spread": 14.0, "gravity": 0.0, "size": Vector2(0.35, 0.8), "aimed": true})
	make("planks", 6, plank, wood, {"amount": 7, "life": 0.9, "speed": Vector2(4, 8), "spread": 55.0, "gravity": 15.0, "tumble": true})
	make("chips", 5, chip, stone, {"amount": 12, "life": 0.7, "speed": Vector2(3, 7), "spread": 60.0, "gravity": 15.0, "tumble": true})
	make("blast", 4, blob, flame, {"amount": 14, "life": 0.35, "speed": Vector2(3, 9), "spread": 80.0, "gravity": 0.0, "size": Vector2(0.9, 1.9)})
	make("soot", 4, blob, soot, {"amount": 12, "life": 1.1, "speed": Vector2(2, 6), "spread": 50.0, "gravity": -2.0, "size": Vector2(0.8, 1.7)})
	make("coins", 5, preload("res://assets/environment/pirate_bay/coin.res"), Scenery.prop_material(), {"amount": 9, "life": 0.7, "speed": Vector2(4, 7), "spread": 28.0, "gravity": 13.0, "tumble": true})

## Lump of four balls, so smoke does not look like a single sphere.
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

func make(label: String, copies: int, mesh: Mesh, material: Material, look: Dictionary) -> void:
	emitters[label] = []
	turn[label] = 0
	for i in copies:
		var bits := CPUParticles3D.new()
		bits.mesh = mesh
		bits.material_override = material
		bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bits.emitting = false
		bits.one_shot = true
		bits.explosiveness = 0.95
		bits.amount = look.amount
		bits.lifetime = look.life
		bits.direction = Vector3.FORWARD if look.has("aimed") else Vector3.UP
		bits.spread = look.get("spread", 180.0)
		bits.initial_velocity_min = look.speed.x
		bits.initial_velocity_max = look.speed.y
		bits.gravity = Vector3.DOWN * look.gravity
		var size: Vector2 = look.get("size", Vector2(0.7, 1.2))
		bits.scale_amount_min = size.x
		bits.scale_amount_max = size.y
		bits.scale_amount_curve = curve([0.25, 1.0]) if look.has("grow") else curve([0.6, 1.0, 0.0])
		if look.has("flat"):
			bits.flatness = 1.0
			bits.angle_max = 360.0
			bits.particle_flag_rotate_y = true
			bits.color_ramp = Gradient.new()
			bits.color_ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		if look.has("aligned"):
			bits.particle_flag_align_y = true
		if look.has("tumble"):
			bits.particle_flag_rotate_y = true
			bits.angle_max = 360.0
			bits.angular_velocity_min = -500.0
			bits.angular_velocity_max = 500.0
		bits.visibility_aabb = AABB(Vector3.ONE * -10.0, Vector3.ONE * 20.0)
		add_child(bits)
		emitters[label].append(bits)

func curve(values: Array) -> Curve:
	var made := Curve.new()
	for i in values.size():
		made.add_point(Vector2(float(i) / (values.size() - 1), values[i]))
	return made

func play(label: String, at: Vector3, direction := Vector3.ZERO) -> void:
	if silent:
		return
	var list: Array = emitters[label]
	var bits: CPUParticles3D = list[turn[label]]
	turn[label] = (turn[label] + 1) % list.size()
	bits.position = at
	if direction != Vector3.ZERO:
		bits.basis = Basis.looking_at(direction)
	bits.restart()
	bits.emitting = true

func splash(at: Vector3) -> void:
	play("drops", at)
	play("column", at)
	play("patch", at)

func muzzle(at: Vector3, direction: Vector3) -> void:
	play("flash", at, direction)
	play("smoke", at, direction)

func impact(at: Vector3, on_boat: bool) -> void:
	play("flash", at, Vector3(0.1, 0, 1).normalized())
	if on_boat:
		play("planks", at)
	else:
		play("chips", at)

func wreck(at: Vector3) -> void:
	play("blast", at + Vector3.UP)
	play("soot", at + Vector3.UP * 1.5)
	play("planks", at + Vector3.UP)
	play("drops", at)
	play("patch", at)
	play("patch", at + Vector3(1.2, 0, 0.6))

func sparkle(at: Vector3) -> void:
	play("coins", at + Vector3.UP * 0.6)
