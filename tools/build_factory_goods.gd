extends RefCounted
## Playable pieces of the factory: five fake products, boxes, station, gate, press, junk, platform and helmet.
const Forge = preload("res://tools/build_factory_forge.gd")
const Kit = preload("res://scripts/prototypes/factory/kit.gd")
const Layout = preload("res://scripts/prototypes/factory/layout.gd")
const Station = preload("res://scripts/prototypes/factory/station.gd")
const CREAM := Color("fff1d8")
const INK := Color("2b3a56")
const STEEL := Color("a9b7c4")
const DARK := Color("53657f")
const RUBBER := Color("3a475c")
const YELLOW := Color("ffbf3a")
const WOOD := Color("c08a54")
const SEAL := Color("c23b34")

static func tilt(degrees: float) -> Basis:
	return Basis(Vector3.RIGHT, deg_to_rad(-degrees))

## They face the camera, which looks down 50 degrees, and stand on y = 0.
static func product(kind: int) -> Forge:
	var it: Forge = [sneaker, phone, handbag, watch, glasses][kind].call()
	# The belt and the hands hold the middle of the part.
	for list in [it.points, it.samples]:
		for i in list.size():
			list[i].y -= 0.24
	return it

static func sneaker() -> Forge:
	var it := Forge.new()
	var red: Color = Kit.COLORS[0]
	it.frame = Transform3D(tilt(14) * Basis(Vector3.UP, 0.16), Vector3(0, 0.02, 0))
	var rows := [[-0.36, 0.06, 0.20], [-0.335, 0.115, 0.31], [-0.24, 0.14, 0.37], [-0.10, 0.14, 0.355], [0.0, 0.14, 0.29], [0.10, 0.145, 0.235], [0.20, 0.15, 0.20], [0.30, 0.13, 0.165], [0.36, 0.075, 0.11]]
	var skin := []
	for row: Array in rows:
		var section := PackedVector3Array()
		for j in 9:
			var angle := PI * j / 8.0
			section.append(Vector3(row[0], 0.06 + signf(sin(angle)) * pow(absf(sin(angle)), 0.62) * (row[2] - 0.04), signf(cos(angle)) * pow(absf(cos(angle)), 0.62) * row[1]))
		skin.append(section)
	it.loft(skin, red)
	# Sole, and a rubber cap on both ends, because nobody checked the original.
	var sole := PackedVector2Array()
	for row: Array in rows:
		sole.append(Vector2(row[0] * 1.07, row[1] * 1.17 + 0.008))
	for i in range(rows.size() - 1, -1, -1):
		sole.append(Vector2(rows[i][0] * 1.07, -rows[i][1] * 1.17 - 0.008))
	it.extrude(Vector3(0, 0.045, 0), sole, 0.10, CREAM, 0.02, Basis(Vector3.RIGHT, PI / 2))
	for end: Array in [[0.315, 0.15, 0.10], [-0.335, 0.10, 0.11]]:
		it.lathe(Vector3(end[0], 0.07, 0), [Vector2(0.10, 0), Vector2(0.088, 0.055), Vector2(0.05, 0.092), Vector2(0, 0.10)], CREAM, 12)
	# The opening and its collar.
	it.frame = it.frame * Transform3D(Basis(Vector3.BACK, -0.08), Vector3(-0.19, 0.372, 0))
	var collar := PackedVector3Array()
	for i in 14:
		var angle := TAU * i / 14.0
		collar.append(Vector3(cos(angle) * 0.125, 0, sin(angle) * 0.085))
	it.pipe(collar, 0.028, red.darkened(0.22), 6, true)
	it.lathe(Vector3(0, 0.006, 0), [Vector2(0.095, 0), Vector2(0, 0.004)], INK, 12)
	it.frame = Transform3D(tilt(14) * Basis(Vector3.UP, 0.16), Vector3(0, 0.02, 0))
	for i in 3:
		var x := -0.025 + i * 0.078
		var top := 0.345 - i * 0.052
		it.box(Vector3(x, top, 0), Vector3(0.036, 0.03, 0.19 + i * 0.01), CREAM, 0.01, Basis(Vector3.BACK, -0.55))
	# An invented squiggle on both sides.
	for s in [-1.0, 1.0]:
		var wave := PackedVector3Array([Vector3(-0.22, 0.14, s * 0.15), Vector3(-0.12, 0.235, s * 0.145), Vector3(-0.04, 0.13, s * 0.155), Vector3(0.05, 0.21, s * 0.145), Vector3(0.15, 0.125, s * 0.16)])
		it.pipe(wave, 0.02, CREAM, 5)
	return it

static func phone() -> Forge:
	var it := Forge.new()
	var blue: Color = Kit.COLORS[1]
	it.frame = Transform3D(tilt(46), Vector3(0, 0.25, 0.02))
	it.gloss = 0.5
	it.extrude(Vector3.ZERO, Forge.rounded(Vector2(0.43, 0.68), 0.085), 0.09, blue, 0.022)
	it.extrude(Vector3(0, 0.03, 0.046), Forge.rounded(Vector2(0.345, 0.52), 0.03), 0.012, Color("dff3ff"), 0.003)
	it.gloss = 0.0
	# Almost a full grid of apps, and two home buttons.
	var apps := [Color("ef5b4c"), blue, Color("ffc531"), blue, Color("35c6bb"), blue, blue, Color("ffc531")]
	for i in apps.size():
		it.box(Vector3((i % 3 - 1) * 0.105, 0.215 - (i / 3) * 0.115, 0.054), Vector3(0.078, 0.078, 0.012), apps[i], 0.0)
	it.box(Vector3(0, -0.175, 0.054), Vector3(0.30, 0.075, 0.012), blue, 0.0)
	for x in [-0.06, 0.06]:
		it.drum(Vector3(x, -0.285, 0.042), 0.032, 0.014, CREAM, 10, Basis(Vector3.RIGHT, PI / 2), 0.004)
	return it

static func handbag() -> Forge:
	var it := Forge.new()
	var gold: Color = Kit.COLORS[2]
	var brown := Color("7a4426")
	it.frame = Transform3D(tilt(24), Vector3(0, 0.05, 0))
	var body := PackedVector2Array([Vector2(-0.33, 0.03), Vector2(-0.30, 0), Vector2(0.30, 0), Vector2(0.33, 0.03), Vector2(0.285, 0.33), Vector2(0.25, 0.36), Vector2(-0.25, 0.36), Vector2(-0.285, 0.33)])
	it.extrude(Vector3.ZERO, body, 0.27, gold, 0.035)
	var flap := PackedVector2Array([Vector2(-0.285, 0.37), Vector2(-0.305, 0.20), Vector2(-0.16, 0.15), Vector2(0, 0.125), Vector2(0.16, 0.15), Vector2(0.305, 0.20), Vector2(0.285, 0.37)])
	it.extrude(Vector3(0, 0, 0.125), flap, 0.05, Color("ffc62e"), 0.012)
	it.box(Vector3(0, 0.365, 0), Vector3(0.53, 0.03, 0.24), Color("ffc62e"), 0.012)
	# One handle is a bit longer than the other.
	it.pipe(Forge.arch(Vector3(-0.17, 0.33, 0.13), Vector3(0.17, 0.33, 0.13), 0.30), 0.032, brown, 6)
	it.pipe(Forge.arch(Vector3(-0.15, 0.33, -0.1), Vector3(0.17, 0.33, -0.1), 0.25), 0.028, brown, 6)
	for x in [-0.17, 0.17]:
		it.box(Vector3(x, 0.31, 0.155), Vector3(0.07, 0.085, 0.03), brown, 0.01)
	it.gloss = 0.6
	it.box(Vector3(0, 0.15, 0.158), Vector3(0.13, 0.10, 0.035), CREAM, 0.012)
	it.box(Vector3(0, 0.15, 0.172), Vector3(0.055, 0.04, 0.03), brown, 0.0)
	return it

static func watch() -> Forge:
	var it := Forge.new()
	var green: Color = Kit.COLORS[3]
	it.frame = Transform3D(tilt(46), Vector3(0, 0.27, 0.02))
	var strap := PackedVector2Array([Vector2(-0.125, -0.20), Vector2(-0.085, -0.37), Vector2(-0.05, -0.405), Vector2(0.05, -0.405), Vector2(0.085, -0.37), Vector2(0.125, -0.20), Vector2(0.125, 0.20), Vector2(0.095, 0.37), Vector2(0.075, 0.39), Vector2(-0.075, 0.39), Vector2(-0.095, 0.37), Vector2(-0.125, 0.20)])
	it.extrude(Vector3.ZERO, strap, 0.055, green, 0.014)
	for i in 3:
		it.box(Vector3(0, -0.25 - i * 0.05, 0.03), Vector3(0.035, 0.022, 0.008), green.darkened(0.5), 0.0)
	it.box(Vector3(0, 0.345, 0.03), Vector3(0.17, 0.045, 0.03), CREAM, 0.008)
	it.box(Vector3(0, 0.27, 0.03), Vector3(0.20, 0.025, 0.012), green.darkened(0.3), 0.0)
	var flat := Basis(Vector3.RIGHT, PI / 2)
	it.gloss = 0.5
	it.drum(Vector3(0, 0, 0.0), 0.225, 0.085, green.darkened(0.18), 20, flat, 0.02)
	# A crown on each side.
	for x in [-0.235, 0.235]:
		it.box(Vector3(x, 0, 0.035), Vector3(0.05, 0.07, 0.05), CREAM, 0.012)
	it.gloss = 0.0
	it.drum(Vector3(0, 0, 0.08), 0.175, 0.012, CREAM, 20, flat, 0.003)
	for i in 4:
		var around := Vector2.from_angle(TAU * i / 4.0) * 0.138
		it.box(Vector3(around.x, around.y, 0.095), Vector3(0.026, 0.026, 0.006), INK, 0.0)
	it.box(Vector3(0.0, 0.05, 0.097), Vector3(0.032, 0.125, 0.008), INK, 0.0)
	it.box(Vector3(0.042, -0.012, 0.097), Vector3(0.10, 0.032, 0.008), SEAL, 0.0, Basis(Vector3.BACK, -0.35))
	return it

static func glasses() -> Forge:
	var it := Forge.new()
	var violet: Color = Kit.COLORS[4]
	it.frame = Transform3D(tilt(38), Vector3(0, 0.215, 0.05))
	# One round lens and one square lens.
	var shapes := [Forge.circle(0.18, 18), Forge.rounded(Vector2(0.345, 0.325), 0.05)]
	var lenses := [Forge.circle(0.118, 16), Forge.rounded(Vector2(0.225, 0.205), 0.03)]
	for i in 2:
		var x := -0.20 if i == 0 else 0.205
		it.extrude(Vector3(x, 0, 0), shapes[i], 0.075, violet, 0.018)
		it.gloss = 0.7
		it.extrude(Vector3(x, 0, 0.036), lenses[i], 0.014, Color("3a2468"), 0.003)
		it.gloss = 0.0
		it.box(Vector3(x - 0.035, 0.04, 0.046), Vector3(0.035, 0.11, 0.005), Color("e9dcff"), 0.0, Basis(Vector3.BACK, -0.6))
	it.box(Vector3(0, 0.075, 0), Vector3(0.12, 0.055, 0.06), violet.lightened(0.15), 0.014)
	for s in [-1.0, 1.0]:
		it.box(Vector3(s * 0.385, 0.09, -0.01), Vector3(0.06, 0.07, 0.07), violet.darkened(0.25), 0.014)
		it.pipe([Vector3(s * 0.385, 0.09, -0.03), Vector3(s * 0.36, 0.11, -0.26), Vector3(s * 0.33, 0.03, -0.34)], 0.022, violet.darkened(0.25), 5)
	return it

## A seal of quality that nobody gave.
static func seal(it: Forge, at: Vector3, turn: Basis, size := 1.0, color := SEAL) -> void:
	var spikes := PackedVector2Array()
	for i in 20:
		spikes.append(Vector2.from_angle(TAU * i / 20.0) * (0.088 if i % 2 else 0.074) * size)
	var kept := it.frame
	it.frame = it.frame * Transform3D(turn, at)
	var fan := PackedVector3Array()
	for point in spikes:
		fan.append(Vector3(point.x, point.y, 0))
	it.flat(fan, Vector3.BACK, color)
	it.box(Vector3(-0.022, -0.008, 0.002) * size, Vector3(0.046, 0.019, 0.002) * size, CREAM, 0.0, Basis(Vector3.BACK, -0.8))
	it.box(Vector3(0.018, 0.005, 0.002) * size, Vector3(0.082, 0.019, 0.002) * size, CREAM, 0.0, Basis(Vector3.BACK, 0.9))
	it.frame = kept

## The body takes the tint, so cardboard and loaded boxes share it.
static func box(spare := false) -> Forge:
	var it := Forge.new()
	var size := Vector3(Kit.BOX, Kit.BOX * 0.86, Kit.BOX)
	var half := size * 0.5
	var tape := Color("35a89f") if spare else Color("f6e2b6")
	it.tinted = true
	it.box(Vector3.ZERO, size, Color.WHITE, 0.028)
	# Folded flaps: a seam on top and a darker lower edge.
	for s in [-1.0, 1.0]:
		it.box(Vector3(s * 0.131, half.y - 0.002, 0), Vector3(0.226, 0.012, size.z - 0.05), Color(1.05, 1.05, 1.05).clamp(), 0.0)
	it.tinted = false
	it.box(Vector3(0, half.y + 0.002, 0), Vector3(0.10, 0.014, size.z + 0.006), tape, 0.0)
	for s in [-1.0, 1.0]:
		it.box(Vector3(0, half.y - 0.055, s * half.z), Vector3(0.10, 0.115, 0.012), tape, 0.0)
	if spare:
		for turn: Basis in [Basis.IDENTITY, Basis(Vector3.UP, PI), Basis(Vector3.UP, PI / 2), Basis(Vector3.UP, -PI / 2)]:
			it.glyph(turn * Vector3(0.14, -0.05, half.z + 0.004), "?", 0.20, INK, turn)
		it.glyph(Vector3(0.152, half.y + 0.008, 0.02), "?", 0.26, INK, Basis(Vector3.RIGHT, -PI / 2))
	else:
		for turn: Basis in [Basis.IDENTITY, Basis(Vector3.UP, PI), Basis(Vector3.UP, PI / 2), Basis(Vector3.UP, -PI / 2)]:
			seal(it, turn * Vector3(0.13, -0.06, half.z + 0.003), turn)
			it.box(turn * Vector3(-0.12, -0.12, half.z), turn * Vector3(0.15, 0.018, 0.006), Color("8a5a34"), 0.0)
			it.box(turn * Vector3(-0.14, -0.085, half.z), turn * Vector3(0.11, 0.018, 0.006), Color("8a5a34"), 0.0)
		seal(it, Vector3(0.147, half.y + 0.007, 0.10), Basis(Vector3.RIGHT, -PI / 2))
	return it

static func pallet(it: Forge, size: float, color := WOOD) -> void:
	for z in [-1.0, 0.0, 1.0]:
		it.box(Vector3(0, 0.045, z * (size * 0.5 - 0.06)), Vector3(size, 0.07, 0.11), color.darkened(0.25), 0.01)
	for i in 6:
		it.box(Vector3((i - 2.5) * size / 6.0, 0.1, 0), Vector3(size / 6.0 - 0.035, 0.035, size), color.lightened(0.06 * (i % 3)), 0.01)

## Tube fence. Rails take the player colour.
static func fence(it: Forge, from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	var along := Basis.looking_at(to - from)
	var middle := (from + to) * 0.5
	it.tinted = true
	it.box(middle + Vector3.UP * 0.92, Vector3(0.10, 0.075, length + 0.04), Color.WHITE, 0.03, along)
	it.box(middle + Vector3.UP * 0.26, Vector3(0.05, 0.20, length - 0.1), Color(0.86, 0.86, 0.86), 0.012, along)
	it.tinted = false
	it.box(middle + Vector3.UP * 0.62, Vector3(0.045, 0.045, length), CREAM, 0.012, along)
	var posts := roundi(length / 1.0)
	for i in range(1, posts):
		var at := from.lerp(to, float(i) / posts)
		it.box(at + Vector3.UP * 0.45, Vector3(0.075, 0.9, 0.075), CREAM, 0.015)
		it.box(at + Vector3.UP * 0.02, Vector3(0.17, 0.04, 0.17), DARK, 0.01)

static func station() -> Forge:
	var it := Forge.new()
	var half := Layout.WIDTH * 0.5
	var deep := Layout.DEPTH * 0.5
	for s in [-1.0, 1.0]:
		fence(it, Vector3(s * half, 0, -deep), Vector3(s * half, 0, deep))
		for z in [-deep, deep]:
			corner_post(it, Vector3(s * half, 0, z), z < 0.0)
	# The slot where the gate sinks.
	it.box(Vector3(0, 0.012, -deep), Vector3(Layout.WIDTH - 0.2, 0.024, 0.26), DARK, 0.008)
	it.box(Vector3(0, 0.02, -deep), Vector3(Layout.WIDTH - 0.3, 0.02, 0.13), RUBBER, 0.0)
	belt(it)
	machine(it)
	it.frame = Transform3D(Basis.IDENTITY, Station.PILE)
	pallet(it, 1.12)
	it.frame = Transform3D.IDENTITY
	return it

static func corner_post(it: Forge, at: Vector3, gate: bool) -> void:
	var tall := 1.22 if gate else 1.02
	it.box(at + Vector3.UP * 0.03, Vector3(0.27, 0.06, 0.27), DARK, 0.015)
	it.box(at + Vector3.UP * tall * 0.5, Vector3(0.17, tall, 0.17), CREAM, 0.03)
	it.tinted = true
	it.box(at + Vector3.UP * (tall + 0.03), Vector3(0.22, 0.10, 0.22), Color.WHITE, 0.035)
	if gate:
		it.box(at + Vector3.UP * 0.72, Vector3(0.185, 0.16, 0.185), Color.WHITE, 0.02)
	it.tinted = false

static func belt(it: Forge) -> void:
	var z := Station.BELT_Z
	var wide := Layout.WIDTH * 0.5
	it.box(Vector3(0, 0.40, z), Vector3(wide * 2.0, 0.17, 0.60), DARK, 0.02)
	for s in [-1.0, 1.0]:
		it.box(Vector3(0, 0.48, z + s * 0.355), Vector3(wide * 2.0 + 0.1, 0.14, 0.09), STEEL, 0.025)
		it.tinted = true
		it.box(Vector3(0, 0.465, z + s * 0.402), Vector3(wide * 2.0 - 0.5, 0.05, 0.012), Color.WHITE, 0.0)
		it.tinted = false
		for i in 9:
			it.drum(Vector3((i - 4) * 0.5, 0.48, z + s * 0.395), 0.032, 0.02, DARK, 8, Basis(Vector3.RIGHT, s * PI / 2), 0.004)
	for x in [-1.7, 0.0, 1.7]:
		for s in [-1.0, 1.0]:
			it.box(Vector3(x, 0.17, z + s * 0.28), Vector3(0.10, 0.34, 0.10), STEEL.darkened(0.2), 0.015)
			it.box(Vector3(x, 0.02, z + s * 0.28), Vector3(0.18, 0.04, 0.18), DARK, 0.01)
		it.box(Vector3(x, 0.14, z), Vector3(0.05, 0.05, 0.5), STEEL.darkened(0.2), 0.01)
	# Hoods where the parts come from and where they leave.
	for s in [-1.0, 1.0]:
		var x: float = s * 2.46
		it.box(Vector3(x, 0.27, z), Vector3(0.50, 0.54, 0.90), STEEL.darkened(0.12), 0.03)
		it.box(Vector3(x, 0.05, z), Vector3(0.58, 0.10, 0.98), DARK, 0.02)
		# The curved cover is open on the side of the belt.
		it.tinted = true
		for side in [-1.0, 1.0]:
			it.box(Vector3(x, 0.77, z + side * 0.43), Vector3(0.50, 0.46, 0.10), Color.WHITE, 0.02)
		it.box(Vector3(x + s * 0.22, 0.80, z), Vector3(0.07, 0.52, 0.84), Color.WHITE, 0.0)
		for side in [-1.0, 1.0]:
			it.box(Vector3(x, 1.035, z + side * 0.415), Vector3(0.54, 0.05, 0.22), Color.WHITE, 0.012, Basis(Vector3.RIGHT, side * 0.72))
		it.box(Vector3(x, 1.10, z), Vector3(0.54, 0.06, 0.72), Color.WHITE, 0.02)
		it.tinted = false
		it.box(Vector3(x, 1.135, z), Vector3(0.36, 0.03, 0.52), CREAM, 0.012)
		for i in 4:
			it.box(Vector3(x, 1.152, z + (i - 1.5) * 0.11), Vector3(0.24, 0.012, 0.045), DARK, 0.0)
		for bx in [-0.21, 0.21]:
			for bz in [-0.30, 0.30]:
				it.drum(Vector3(x + bx, 1.125, z + bz), 0.022, 0.018, CREAM, 6, Basis.IDENTITY, 0.0)
		it.box(Vector3(x + s * 0.17, 0.80, z), Vector3(0.03, 0.50, 0.76), RUBBER, 0.0)
		for i in 5:
			it.box(Vector3(x - s * 0.245, 1.0, z + (i - 2) * 0.155), Vector3(0.02, 0.12, 0.13), RUBBER.lightened(0.1), 0.0)

static func machine(it: Forge) -> void:
	it.frame = Transform3D(Basis.IDENTITY, Station.MACHINE)
	it.box(Vector3(0, 0.05, 0), Vector3(1.18, 0.10, 0.68), DARK, 0.02)
	it.tinted = true
	it.box(Vector3(0, 0.34, 0), Vector3(1.10, 0.50, 0.60), Color.WHITE, 0.04)
	it.box(Vector3(0, 1.10, 0), Vector3(1.16, 0.23, 0.46), Color.WHITE, 0.05)
	it.tinted = false
	it.gloss = 0.35
	it.box(Vector3(0, 0.63, 0), Vector3(1.22, 0.10, 0.72), STEEL, 0.025)
	it.box(Vector3(0, 0.695, 0), Vector3(0.56, 0.05, 0.46), STEEL.darkened(0.35), 0.015)
	for s in [-1.0, 1.0]:
		it.box(Vector3(s * 0.49, 0.84, 0), Vector3(0.13, 0.36, 0.30), STEEL.lightened(0.1), 0.03)
		it.drum(Vector3(s * 0.26, 0.70, 0), 0.032, 0.32, STEEL.lightened(0.25), 8)
	it.gloss = 0.0
	for s in [-1.0, 1.0]:
		var turn := Basis.IDENTITY if s > 0.0 else Basis(Vector3.UP, PI)
		# Hazard plate on the head, drawer and vents on the cabinet, the same on both sides.
		it.box(turn * Vector3(0, 1.10, 0.232), Vector3(0.72, 0.13, 0.02), YELLOW, 0.0)
		for i in 5:
			it.flat([turn * Vector3(-0.30 + i * 0.145, 1.036, 0.2435), turn * Vector3(-0.235 + i * 0.145, 1.036, 0.2435), turn * Vector3(-0.285 + i * 0.145, 1.164, 0.2435), turn * Vector3(-0.35 + i * 0.145, 1.164, 0.2435)], turn * Vector3.BACK, INK)
		it.box(turn * Vector3(-0.22, 0.34, 0.305), Vector3(0.50, 0.32, 0.02), CREAM, 0.0)
		it.box(turn * Vector3(-0.22, 0.43, 0.325), Vector3(0.20, 0.035, 0.03), DARK, 0.01)
		it.box(turn * Vector3(-0.22, 0.335, 0.317), Vector3(0.46, 0.014, 0.006), DARK, 0.0)
		for i in 4:
			it.box(turn * Vector3(0.29, 0.22 + i * 0.08, 0.303), Vector3(0.27, 0.035, 0.016), DARK, 0.0)
		for i in 2:
			it.drum(turn * Vector3(0.49, 0.78 + i * 0.1, 0.15), 0.033, 0.03, [SEAL, YELLOW][i], 8, turn * Basis(Vector3.RIGHT, PI / 2), 0.006)
	# Collar of the lamp.
	it.drum(Vector3(0.43, 1.21, 0), 0.155, 0.05, DARK, 14)
	it.frame = Transform3D.IDENTITY

## The moving part of the press.
static func ram() -> Forge:
	var it := Forge.new()
	it.gloss = 0.4
	it.drum(Vector3(0, 0.07, 0), 0.085, 0.16, STEEL.lightened(0.2), 10)
	it.box(Vector3(0, 0.03, 0), Vector3(0.62, 0.09, 0.40), DARK, 0.025)
	it.gloss = 0.0
	it.tinted = true
	it.box(Vector3(0, 0.082, 0), Vector3(0.50, 0.02, 0.30), Color.WHITE, 0.0)
	return it

static func lamp() -> Forge:
	var it := Forge.new()
	it.tinted = true
	it.glow = 1.0
	it.lathe(Vector3.ZERO, [Vector2(0.125, 0), Vector2(0.13, 0.10), Vector2(0.105, 0.19), Vector2(0.055, 0.235), Vector2(0, 0.245)], Color.WHITE, 14)
	return it

static func gate() -> Forge:
	var it := Forge.new()
	var wide := Layout.WIDTH - 0.22
	var z := -Layout.DEPTH * 0.5
	it.tinted = true
	it.box(Vector3(0, 0.90, z), Vector3(wide, 0.10, 0.11), Color.WHITE, 0.03)
	it.box(Vector3(0, 0.14, z), Vector3(wide, 0.12, 0.11), Color.WHITE, 0.03)
	it.box(Vector3(0, 0.38, z), Vector3(wide, 0.34, 0.06), Color.WHITE, 0.012)
	it.tinted = false
	for s in [-1.0, 1.0]:
		for i in 9:
			var x := (i - 4) * 0.47
			it.flat([Vector3(x - 0.15, 0.225, z + s * 0.032), Vector3(x + 0.04, 0.225, z + s * 0.032), Vector3(x + 0.15, 0.535, z + s * 0.032), Vector3(x - 0.04, 0.535, z + s * 0.032)], Vector3(0, 0, s), CREAM)
	for i in 6:
		it.box(Vector3((i - 2.5) * 0.82, 0.5, z), Vector3(0.08, 0.88, 0.085), CREAM, 0.015)
	return it

## Burst of scrap that fills the press and hangs over the bench.
static func junk() -> Forge:
	var it := Forge.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var tones := [Color("96705a"), Color("b58a62"), Color("7c8799"), Color("a67a55"), Color("6f6a7c")]
	for i in 15:
		var angle := i * 2.4
		var reach := 0.13 + 0.030 * i
		var size := Vector3(rng.randf_range(0.22, 0.38), rng.randf_range(0.14, 0.26), rng.randf_range(0.18, 0.32))
		it.box(Vector3(cos(angle) * reach * 1.15, 0.12 + 0.34 * (1.0 - reach / 0.62) + rng.randf() * 0.08, sin(angle) * reach * 0.75), size, tones[i % 5], 0.03, Basis.from_euler(Vector3(rng.randf() * 3, rng.randf() * 3, rng.randf() * 3)))
	# A spring, a bent pipe, a gear and a lost sole stick out.
	var coil := PackedVector3Array()
	for i in 41:
		coil.append(Vector3(0.24 + 0.002 * i + cos(i * 0.82) * 0.10, 0.34 + i * 0.0155, 0.08 + sin(i * 0.82) * 0.10))
	it.pipe(coil, 0.022, Color("dfe7ee"), 5)
	it.pipe([Vector3(-0.2, 0.2, 0.1), Vector3(-0.42, 0.62, 0.14), Vector3(-0.66, 0.70, 0.2)], 0.05, Color("c9773a"), 7)
	var gear := PackedVector2Array()
	for i in 32:
		gear.append(Vector2.from_angle(TAU * i / 32.0) * (0.20 if i % 4 < 2 else 0.15))
	it.extrude(Vector3(-0.14, 0.56, 0.16), gear, 0.07, Color("8d99a6"), 0.012, Basis.from_euler(Vector3(-0.7, 0.3, 0.4)))
	it.drum(Vector3(-0.14, 0.56, 0.16), 0.05, 0.06, INK, 8, Basis.from_euler(Vector3(-0.7, 0.3, 0.4)) * Basis(Vector3.RIGHT, PI / 2))
	# A warning that reads on any player colour. The station turns it to the camera.
	var lean := tilt(42)
	var spot := Vector3(0.02, 0.66, 0.34)
	it.extrude(spot, [Vector2(-0.37, -0.24), Vector2(-0.32, -0.30), Vector2(0.32, -0.30), Vector2(0.37, -0.24), Vector2(0.05, 0.33), Vector2(-0.05, 0.33)], 0.07, INK, 0.015, lean)
	it.glow = 0.5
	it.flat([spot + lean * Vector3(-0.26, -0.215, 0.04), spot + lean * Vector3(0.26, -0.215, 0.04), spot + lean * Vector3(0, 0.25, 0.04)], lean * Vector3.BACK, Color("ffd83d"))
	it.glow = 0.0
	it.box(spot + lean * Vector3(0, 0.02, 0.045), Vector3(0.062, 0.20, 0.012), INK, 0.0, lean)
	it.box(spot + lean * Vector3(0, -0.145, 0.045), Vector3(0.062, 0.062, 0.012), INK, 0.0, lean)
	it.extrude(Vector3(0.52, 0.16, 0.24), Forge.rounded(Vector2(0.44, 0.17), 0.08), 0.06, CREAM.darkened(0.15), 0.012, Basis.from_euler(Vector3(-1.1, 0.5, 0.5)))
	return it

static func deck() -> Forge:
	var it := Forge.new()
	var wide := Layout.PLATFORM
	it.lathe(Vector3.ZERO, [Vector2(0, 0.02), Vector2(wide - 0.16, 0.02), Vector2(wide - 0.05, 0.08), Vector2(wide - 0.05, 0.25), Vector2(wide - 0.16, 0.29)], DARK, 48)
	# Striped rim.
	for i in 32:
		var a := TAU * i / 32.0
		var b := TAU * (i + 1) / 32.0
		var da := Vector3(sin(a), 0, cos(a))
		var db := Vector3(sin(b), 0, cos(b))
		var paint := YELLOW if i % 2 else INK
		it.facet([da * wide + Vector3.UP * 0.10, db * wide + Vector3.UP * 0.10, db * wide + Vector3.UP * 0.27, da * wide + Vector3.UP * 0.27], [da, db, db, da], paint)
		it.facet([da * wide + Vector3.UP * 0.27, db * wide + Vector3.UP * 0.27, db * (wide - 0.03) + Vector3.UP * 0.30, da * (wide - 0.03) + Vector3.UP * 0.30], [da, db, Vector3.UP, Vector3.UP], paint)
		it.flat([da * (wide - 0.03) + Vector3.UP * 0.30, db * (wide - 0.03) + Vector3.UP * 0.30, db * (wide - 0.20) + Vector3.UP * 0.30, da * (wide - 0.20) + Vector3.UP * 0.30], Vector3.UP, paint)
		it.flat([da * wide + Vector3.UP * 0.10, db * wide + Vector3.UP * 0.10, db * (wide - 0.1) + Vector3.UP * 0.05, da * (wide - 0.1) + Vector3.UP * 0.05], (da + db) * 0.5 + Vector3.DOWN, DARK)
	# Plates of steel with raised lozenges.
	it.gloss = 0.25
	var plate := Color("71829a")
	it.lathe(Vector3.ZERO, [Vector2(wide - 0.20, 0.298), Vector2(0, 0.298)], plate, 32)
	it.gloss = 0.0
	for x in range(-7, 8):
		for z in range(-7, 8):
			var at := Vector2(x, z) * 0.185
			if at.length() < wide - 0.30:
				it.box(Vector3(at.x, 0.299, at.y), Vector3(0.10, 0.006, 0.026), plate.lightened(0.22), 0.0, Basis(Vector3.UP, PI / 4 if (x + z) % 2 else -PI / 4))
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI / 2)
		it.box(turn * Vector3(0, 0.36, wide - 0.14), Vector3(0.20, 0.14, 0.13), DARK, 0.03, turn)
		it.pipe(Forge.arch(turn * Vector3(-0.06, 0.40, wide - 0.14), turn * Vector3(0.06, 0.40, wide - 0.14), 0.11, 6), 0.024, STEEL, 5)
	return it

const HOOK := 2.4
## Slings and hook block. The long cable above them is a separate, fading mesh.
static func hook() -> Forge:
	var it := Forge.new()
	for i in 4:
		var turn := Basis(Vector3.UP, i * PI / 2)
		it.pipe([turn * Vector3(0, 0.48, Layout.PLATFORM - 0.14), Vector3(0, HOOK - 0.1, 0) + turn * Vector3(0, 0, 0.05)], 0.022, INK, 5)
	it.pipe([Vector3(0.0, HOOK + 0.16, 0), Vector3(0.0, HOOK + 0.05, 0), Vector3(0.11, HOOK - 0.02, 0), Vector3(0.11, HOOK - 0.14, 0), Vector3(0, HOOK - 0.21, 0), Vector3(-0.10, HOOK - 0.15, 0), Vector3(-0.11, HOOK - 0.06, 0)], 0.045, STEEL.lightened(0.1), 7)
	it.box(Vector3(0, HOOK + 0.36, 0), Vector3(0.40, 0.44, 0.24), YELLOW, 0.06)
	for s in [-1.0, 1.0]:
		it.box(Vector3(0, HOOK + 0.36, s * 0.122), Vector3(0.40, 0.09, 0.01), INK, 0.0)
		it.drum(Vector3(0, HOOK + 0.44, s * 0.10), 0.09, 0.05, DARK, 12, Basis(Vector3.RIGHT, s * PI / 2))
	return it

## Hard hat on the head bone. Ridge and brim show where the worker looks.
static func helmet() -> Forge:
	var it := Forge.new()
	it.gloss = 0.25
	it.tinted = true
	it.lathe(Vector3.ZERO, [Vector2(0.325, 0), Vector2(0.325, 0.10), Vector2(0.295, 0.20), Vector2(0.215, 0.285), Vector2(0.10, 0.325), Vector2(0, 0.33)], Color.WHITE, 18)
	var brim := PackedVector2Array()
	for i in 22:
		var way := Vector2.from_angle(TAU * i / 22.0)
		brim.append(way * (0.338 + 0.13 * pow(maxf(0.0, way.y), 1.5)))
	it.extrude(Vector3(0, 0.005, 0), brim, 0.05, Color(0.80, 0.80, 0.80), 0.012, Basis(Vector3.RIGHT, PI / 2))
	it.tinted = false
	for x in [-0.11, 0.0, 0.11]:
		var ridge := PackedVector3Array()
		for i in 7:
			var angle := lerpf(-0.95, 0.95, i / 6.0)
			ridge.append(Vector3(x, 0.338 * cos(angle) - (0.022 if x else 0.0), 0.325 * sin(angle)))
		it.tinted = x != 0.0
		it.pipe(ridge, 0.036 if x == 0.0 else 0.022, CREAM if x == 0.0 else Color.WHITE, 5)
	it.tinted = false
	return it

## Crash rail of one metre. The hall stretches it over each piece of the collision.
static func rail() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.05, 0), Vector3(0.24, 0.10, 1.02), DARK, 0.02)
	it.box(Vector3(0, 0.37, 0), Vector3(0.11, 0.21, 1.02), YELLOW, 0.03)
	for s in [-1.0, 1.0]:
		for i in 3:
			var z := (i - 1) * 0.30
			it.flat([Vector3(s * 0.0565, 0.29, z - 0.11), Vector3(s * 0.0565, 0.29, z + 0.03), Vector3(s * 0.0565, 0.45, z + 0.11), Vector3(s * 0.0565, 0.45, z - 0.03)], Vector3(s, 0, 0), INK)
	return it

static func rail_post() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.25, 0), Vector3(0.17, 0.50, 0.13), CREAM, 0.03)
	it.box(Vector3(0, 0.50, 0), Vector3(0.19, 0.05, 0.15), INK, 0.015)
	return it
