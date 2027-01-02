extends RefCounted
## The bottle and the scenery of the frozen lake. Each piece is one mesh, placed by scripts/prototypes/lake/scenery.gd.
const Forge = preload("res://tools/build_factory_forge.gd")
const SNOW := Color("c6d3df")
const SNOW_SHADE := Color("aabccd")
const PINE := Color("5d9180")
const PINE_DARK := Color("48776c")
const WOOD := Color("a67c56")
const WOOD_DARK := Color("7c5a40")
const CREAM := Color("eee3cd")
const ROSE := Color("cf7468")
const TEAL := Color("5a9c97")
const BLUE := Color("6c93b8")
const SUN := Color("dcb865")
const INK := Color("36445a")
const STEEL := Color("98a6b4")
const WATER := Color("1d4a68")

static func all() -> Dictionary:
	return {
		"pine": pine(3.4, 1.12, 5), "pine_small": pine(2.2, 0.82, 9), "rock": rock(3), "rock_flat": rock(8), "reeds": reeds(),
		"hut": hut(), "car": car(), "parasol": parasol(ROSE), "parasol_teal": parasol(TEAL), "lounger": lounger(ROSE), "lounger_teal": lounger(TEAL),
		"towel": towel(BLUE, CREAM), "towel_sun": towel(SUN, ROSE), "cooler": cooler(), "fishing": fishing(), "grill": grill(), "radio": radio(),
		"ball": ball(), "ring": ring(), "castle": castle(), "boots": boots(), "sandals": sandals(), "sign": sign_post(), "logs": logs(), "sled": sled(),
	}

static func bottle() -> Forge:
	var it := Forge.new()
	var glass := Color("2f9fe6")
	it.gloss = 1.0
	it.lathe(Vector3(0, -0.24, 0), [Vector2(0, 0), Vector2(0.15, 0), Vector2(0.175, 0.03), Vector2(0.175, 0.40), Vector2(0.15, 0.47), Vector2(0.075, 0.55), Vector2(0.062, 0.62), Vector2(0.062, 0.80)], glass, 14, Basis.IDENTITY, {4: glass.lightened(0.22), 5: glass.lightened(0.3)})
	it.gloss = 0.1
	it.lathe(Vector3(0, -0.24, 0), [Vector2(0.184, 0.085), Vector2(0.184, 0.13)], Color("ff6554"), 14)
	it.lathe(Vector3(0, -0.24, 0), [Vector2(0.184, 0.13), Vector2(0.184, 0.345)], Color("fff6e4"), 14)
	# A snow star on the label, on both faces.
	for turn in [0.0, PI]:
		for arm in 3:
			it.box(Basis(Vector3.UP, turn) * Vector3(0, 0.0, 0.181), Vector3(0.035, 0.17, 0.012), Color("2467b0"), 0.0, Basis(Vector3.UP, turn) * Basis(Vector3.BACK, arm * PI / 3.0))
	it.gloss = 0.5
	it.drum(Vector3(0, 0.52, 0), 0.088, 0.13, Color("ff4f3e"), 12, Basis.IDENTITY, 0.025)
	return it

## One ring of branches with a ragged rim, and snow on the upper part.
static func branches(it: Forge, y: float, radius: float, height: float, rng: RandomNumberGenerator) -> void:
	var sides := 18
	var rim := PackedVector3Array()
	var middle := PackedVector3Array()
	var top := Vector3(0, y + height, 0)
	for i in sides:
		var way := Vector3(sin(TAU * i / sides), 0, cos(TAU * i / sides))
		var out := radius * (1.0 if i % 2 == 0 else 0.72) * rng.randf_range(0.92, 1.06)
		rim.append(way * out + Vector3.UP * (y - (0.06 if i % 2 == 0 else -0.05)))
		var part := 0.72 if i % 2 == 0 else 0.5
		middle.append(top.lerp(rim[i], part * rng.randf_range(0.9, 1.1)))
	for i in sides:
		var j := (i + 1) % sides
		var na := (rim[i] * Vector3(1, 0, 1)).normalized() + Vector3.UP * 0.8
		var nb := (rim[j] * Vector3(1, 0, 1)).normalized() + Vector3.UP * 0.8
		it.facet([rim[i], rim[j], middle[j], middle[i]], [na, nb, nb, na], PINE if i % 4 < 2 else PINE_DARK)
		var lift := Vector3.UP * 0.035
		it.facet([middle[i] + lift, middle[j] + lift, top + lift], [na + Vector3.UP, nb + Vector3.UP, Vector3.UP], SNOW if i % 4 < 2 else SNOW_SHADE.lerp(SNOW, 0.6))
		it.facet([rim[i], rim[j], Vector3(0, y + 0.1, 0)], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], PINE_DARK.darkened(0.3))

static func pine(height: float, radius: float, seed_value: int) -> Forge:
	var it := Forge.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	it.drum(Vector3(0, -0.3, 0), 0.13, height * 0.3 + 0.3, WOOD_DARK, 8)
	var tiers := 5 if height > 3.0 else 4
	for i in tiers:
		var part := float(i) / tiers
		branches(it, height * (0.14 + part * 0.72), radius * (1.0 - part * 0.82), height * (0.34 - part * 0.1), rng)
	return it

static func rock(seed_value: int) -> Forge:
	var it := Forge.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var wide := Vector3(0.62, 0.42, 0.46) if seed_value == 3 else Vector3(0.5, 0.2, 0.4)
	var rows: Array[PackedVector3Array] = []
	for r in 4:
		var line := PackedVector3Array()
		for i in 9:
			var way := Vector3(sin(TAU * i / 9.0), 0, cos(TAU * i / 9.0))
			line.append((way * [1.0, 1.04, 0.72, 0.3][r] * rng.randf_range(0.86, 1.1) + Vector3.UP * [-0.5, 0.25, 0.85, 1.05][r]) * wide)
		rows.append(line)
	for r in 3:
		for i in 9:
			var j := (i + 1) % 9
			var face := (rows[r][j] - rows[r][i]).cross(rows[r + 1][i] - rows[r][i]).normalized()
			it.flat([rows[r][i], rows[r][j], rows[r + 1][j], rows[r + 1][i]], face, SNOW if r == 2 or r == 1 and i % 3 == 0 else Color("7f8c9c").darkened(0.1 * (i % 2)))
	it.flat(rows[3], Vector3.UP, SNOW)
	return it

static func reeds() -> Forge:
	var it := Forge.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 11:
		var foot := Vector3(rng.randf_range(-0.24, 0.24), -0.15, rng.randf_range(-0.16, 0.16))
		var tip := foot * 1.9 + Vector3(0, rng.randf_range(0.45, 0.85), 0)
		it.pipe([foot, foot.lerp(tip, 0.6) + Vector3.UP * 0.05, tip], 0.016, [Color("b59a6a"), Color("c8b184"), Color("98835c")][i % 3], 3)
		if i % 3 == 0:
			it.drum(tip - Vector3.UP * 0.1, 0.036, 0.17, WOOD_DARK, 6)
	return it


static func hut() -> Forge:
	var it := Forge.new()
	for row in 6:
		var tone := WOOD if row % 2 else WOOD.darkened(0.09)
		for z in [-0.85, 0.85]:
			it.drum(Vector3(-1.42, 0.14 + row * 0.25, z), 0.14, 2.84, tone, 8, Basis(Vector3.BACK, -PI * 0.5), 0.01)
		for x in [-1.25, 1.25]:
			it.drum(Vector3(x, 0.14 + row * 0.25, -1.02), 0.14, 2.04, tone, 8, Basis(Vector3.RIGHT, PI * 0.5), 0.01)
	it.box(Vector3(-0.45, 0.68, 0.99), Vector3(0.72, 1.3, 0.1), TEAL, 0.02)
	it.box(Vector3(-0.22, 0.68, 1.05), Vector3(0.07, 0.07, 0.05), SUN, 0.01)
	it.box(Vector3(0.62, 0.9, 0.99), Vector3(0.66, 0.56, 0.08), CREAM, 0.02)
	it.box(Vector3(0.62, 0.9, 1.03), Vector3(0.52, 0.42, 0.04), Color("f0cf86"), 0.0)
	it.box(Vector3(0.62, 0.9, 1.06), Vector3(0.05, 0.42, 0.03), CREAM, 0.0)
	# The ridge runs across the screen, so one slope of snow faces the camera.
	for side in [-1.0, 1.0]:
		var turn := Basis(Vector3.RIGHT, side * 0.58)
		it.box(Vector3(0, 1.93, side * 0.66), Vector3(3.3, 0.09, 1.7), WOOD_DARK, 0.02, turn)
		for i in 9:
			it.box(Vector3(-1.48 + i * 0.37, 1.965, side * 0.66), Vector3(0.34, 0.05, 1.7), Color("56708c") if i % 2 else Color("4d6580"), 0.01, turn)
		# Snow slid off and stayed near the ridge. The bare boards are behind the points of the match.
		for i in 6:
			var long: float = [0.42, 0.6, 0.35, 0.5, 0.66, 0.4][i]
			it.box(Vector3(-1.34 + i * 0.535, 2.0, side * 0.66) + turn * Vector3(0, 0.03, side * (long * 0.5 - 0.84)), Vector3(0.56, 0.12, long), SNOW, 0.05, turn)
		for x in [-1.25, 1.25]:
			it.flat([Vector3(x + signf(x) * 0.1, 1.45, -0.9), Vector3(x + signf(x) * 0.1, 1.45, 0.9), Vector3(x + signf(x) * 0.1, 2.2, 0)], Vector3(signf(x), 0, 0), WOOD)
	it.box(Vector3(0.85, 2.45, -0.35), Vector3(0.42, 0.9, 0.42), Color("9a6f63"), 0.03)
	it.box(Vector3(0.85, 2.92, -0.35), Vector3(0.52, 0.09, 0.52), SNOW, 0.03)
	# A lifebuoy waits beside the door.
	lifebuoy(it, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(1.16, 1.0, 1.06)), 0.2, 0.07)
	return it

static func lifebuoy(it: Forge, pose: Transform3D, radius: float, thick: float, color := ROSE) -> void:
	var kept := it.frame
	it.frame = it.frame * pose
	for part in 8:
		var path := PackedVector3Array()
		for i in 4:
			var turn := TAU * (part + i / 3.0) / 8.0
			path.append(Vector3(sin(turn), 0, cos(turn)) * radius)
		it.pipe(path, thick, color if part % 2 else CREAM, 8)
	it.frame = kept

static func car() -> Forge:
	var it := Forge.new()
	var paint := Color("7ba39a")
	it.gloss = 0.5
	it.extrude(Vector3.ZERO, PackedVector2Array([Vector2(-1.78, 0.30), Vector2(1.76, 0.30), Vector2(1.8, 0.62), Vector2(1.74, 0.80), Vector2(0.82, 0.88), Vector2(-1.1, 0.88), Vector2(-1.76, 0.82), Vector2(-1.82, 0.62)]), 1.52, paint, 0.05)
	it.extrude(Vector3.ZERO, PackedVector2Array([Vector2(-1.14, 0.84), Vector2(0.84, 0.84), Vector2(0.46, 1.34), Vector2(-0.94, 1.36)]), 1.34, INK, 0.03)
	it.box(Vector3(-0.24, 1.37, 0), Vector3(1.44, 0.07, 1.36), paint, 0.03)
	for z in [-0.655, 0.655]:
		for x: float in [-1.02, -0.22, 0.62]:
			var lean: float = {-1.02: -0.34, -0.22: 0.0, 0.62: 0.62}[x]
			it.box(Vector3(x, 1.1, z), Vector3(0.08, 0.56, 0.05), paint, 0.0, Basis(Vector3.BACK, lean))
	it.box(Vector3(0, 0.56, 0), Vector3(3.5, 0.05, 1.56), CREAM, 0.0)
	for x in [-1.84, 1.84]:
		it.box(Vector3(x, 0.44, 0), Vector3(0.12, 0.13, 1.56), STEEL, 0.03)
	for z in [-0.52, 0.52]:
		it.drum(Vector3(1.76, 0.66, z), 0.13, 0.06, CREAM, 12, Basis(Vector3.BACK, -PI * 0.5))
		it.box(Vector3(-1.80, 0.68, z), Vector3(0.05, 0.14, 0.24), ROSE, 0.0)
	it.gloss = 0.0
	for x in [-1.12, 1.14]:
		for z in [-0.7, 0.7]:
			it.drum(Vector3(x, 0.27, z - 0.11), 0.29, 0.22, INK.darkened(0.3), 14, Basis(Vector3.RIGHT, PI * 0.5), 0.04)
			it.drum(Vector3(x, 0.27, z - 0.125), 0.13, 0.25, STEEL, 10, Basis(Vector3.RIGHT, PI * 0.5), 0.01)
	# Ready for the beach: a surfboard and a rubber ring on the roof, over some snow.
	it.box(Vector3(-1.45, 0.88, -0.1), Vector3(0.46, 0.08, 1.1), SNOW, 0.035)
	for x in [-0.75, 0.25]:
		it.box(Vector3(x, 1.45, 0), Vector3(0.06, 0.07, 1.34), INK, 0.01)
	var board := PackedVector2Array()
	for i in 20:
		var turn := TAU * i / 20.0
		board.append(Vector2(cos(turn) * 1.3, sin(turn) * 0.27 * (1.0 - 0.18 * cos(turn))))
	it.extrude(Vector3(-0.1, 1.53, -0.3), board, 0.07, CREAM, 0.02, Basis(Vector3.RIGHT, -PI * 0.5))
	it.box(Vector3(-0.1, 1.57, -0.3), Vector3(2.3, 0.01, 0.07), TEAL, 0.0)
	lifebuoy(it, Transform3D(Basis.IDENTITY, Vector3(-0.25, 1.57, 0.33)), 0.25, 0.09, SUN)
	return it

static func parasol(color: Color) -> Forge:
	var it := Forge.new()
	it.drum(Vector3(0, -0.2, 0), 0.035, 2.1, CREAM, 6)
	it.lathe(Vector3.ZERO, [Vector2(0.34, -0.05), Vector2(0.26, 0.1), Vector2(0.0, 0.17)], SNOW, 10)
	# Leans back to show its stripes.
	it.frame = Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 1.5, 0))
	var sides := 10
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var da := Vector3(sin(a), 0, cos(a))
		var db := Vector3(sin(b), 0, cos(b))
		var tone := color if i % 2 else CREAM
		var inner := 0.62
		it.facet([da * 1.15 + Vector3.UP * 0.02, db * 1.15 + Vector3.UP * 0.02, db * inner + Vector3.UP * 0.3, da * inner + Vector3.UP * 0.3], [da + Vector3.UP, db + Vector3.UP, db * 0.6 + Vector3.UP, da * 0.6 + Vector3.UP], tone)
		it.facet([da * inner + Vector3.UP * 0.3, db * inner + Vector3.UP * 0.3, Vector3.UP * 0.46], [da * 0.6 + Vector3.UP, db * 0.6 + Vector3.UP, Vector3.UP], tone)
		it.facet([da * 1.15 + Vector3.UP * 0.02, db * 1.15 + Vector3.UP * 0.02, db * 1.13 + Vector3.DOWN * 0.1, da * 1.13 + Vector3.DOWN * 0.1], [da, db, db, da], tone.darkened(0.08))
		it.facet([da * 1.14, db * 1.14, Vector3.UP * 0.4], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], tone.darkened(0.35))
	it.lathe(Vector3(0.05, 0.36, -0.05), [Vector2(0.42, -0.02), Vector2(0.34, 0.1), Vector2(0.16, 0.17), Vector2(0, 0.18)], SNOW, 10)
	return it

static func lounger(color: Color) -> Forge:
	var it := Forge.new()
	for x in [-0.33, 0.33]:
		it.box(Vector3(x, 0.3, 0.2), Vector3(0.06, 0.07, 1.5), WOOD, 0.015)
		for z in [-0.35, 0.8]:
			it.box(Vector3(x, 0.1, z), Vector3(0.06, 0.4, 0.07), WOOD, 0.015)
	for i in 6:
		it.box(Vector3(0, 0.35, 0.85 - i * 0.22), Vector3(0.66, 0.05, 0.205), color if i % 2 else CREAM, 0.012)
	var back := Basis(Vector3.RIGHT, 0.75)
	for i in 4:
		it.box(Vector3(0, 0.38, -0.44) + back * Vector3(0, 0.0, -0.12 - i * 0.22), Vector3(0.66, 0.05, 0.205), color if i % 2 else CREAM, 0.012, back)
	it.box(Vector3(0, 0.45, -0.42) + back * Vector3(0, 0.0, -0.66), Vector3(0.46, 0.1, 0.2), CREAM, 0.04, back)
	return it

static func towel(color: Color, other: Color) -> Forge:
	var it := Forge.new()
	for i in 7:
		it.box(Vector3(0, 0.03 + 0.012 * sin(i * 1.7), -0.66 + i * 0.22), Vector3(0.84, 0.035, 0.22), other if i in [1, 5] else color, 0.0, Basis(Vector3.RIGHT, 0.05 * cos(i * 1.7)))
	# Sunglasses and a book left on it.
	it.gloss = 0.8
	for x in [-0.09, 0.09]:
		it.drum(Vector3(0.1 + x, 0.06, -0.38), 0.07, 0.03, INK, 10)
	it.gloss = 0.0
	it.box(Vector3(-0.2, 0.08, 0.02), Vector3(0.24, 0.05, 0.32), ROSE if color != SUN else TEAL, 0.0, Basis(Vector3.UP, 0.4))
	return it

static func cooler() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.22, 0), Vector3(0.74, 0.44, 0.46), BLUE, 0.04)
	it.box(Vector3(0, 0.48, 0), Vector3(0.78, 0.12, 0.5), CREAM, 0.035)
	it.pipe([Vector3(-0.36, 0.42, 0.26), Vector3(-0.3, 0.3, 0.3), Vector3(0.3, 0.3, 0.3), Vector3(0.36, 0.42, 0.26)], 0.022, CREAM, 6)
	return it

static func fishing() -> Forge:
	var it := Forge.new()
	it.lathe(Vector3.ZERO, [Vector2(0.52, -0.02), Vector2(0.46, 0.06), Vector2(0.36, 0.05), Vector2(0.33, -0.01)], SNOW, 14)
	it.gloss = 0.8
	it.flat(ring_of(0.34, 0.012, 14), Vector3.UP, WATER)
	it.gloss = 0.0
	# Rod on a forked stick, line straight into the hole.
	it.pipe([Vector3(0.62, -0.1, 0.25), Vector3(0.62, 0.34, 0.25)], 0.028, WOOD_DARK, 6)
	it.pipe([Vector3(1.05, 0.08, 0.42), Vector3(0.62, 0.36, 0.25), Vector3(0.05, 0.78, 0.02)], 0.026, ROSE, 6)
	it.pipe([Vector3(0.05, 0.78, 0.02), Vector3(0.02, 0.0, 0.01)], 0.007, INK, 4)
	it.drum(Vector3(0.9, 0.16, 0.28), 0.06, 0.1, INK, 10, Basis(Vector3.RIGHT, PI * 0.5))
	# Stool and a bucket with the catch.
	for x in [-0.14, 0.14]:
		for z in [-0.12, 0.12]:
			it.box(Vector3(1.25 + x, 0.14, -0.28 + z), Vector3(0.045, 0.3, 0.045), WOOD_DARK, 0.0)
	it.box(Vector3(1.25, 0.31, -0.28), Vector3(0.42, 0.06, 0.36), TEAL, 0.02)
	it.lathe(Vector3(-0.72, 0, 0.3), [Vector2(0.15, 0), Vector2(0.2, 0.3), Vector2(0.175, 0.3), Vector2(0.16, 0.2), Vector2(0, 0.2)], STEEL, 12)
	for s in [-1.0, 1.0]:
		it.extrude(Vector3(-0.72 + s * 0.05, 0.36, 0.3), PackedVector2Array([Vector2(-0.07, -0.16), Vector2(0.06, -0.14), Vector2(0.03, 0.04), Vector2(0.11, 0.17), Vector2(-0.08, 0.16), Vector2(-0.03, 0.04)]), 0.05, BLUE.lightened(0.2), 0.01, Basis(Vector3.BACK, s * 0.3))
	return it

static func ring_of(radius: float, y: float, sides: int) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in sides:
		result.append(Vector3(sin(TAU * i / sides) * radius, y, cos(TAU * i / sides) * radius))
	return result

static func grill() -> Forge:
	var it := Forge.new()
	for x in [-0.5, 0.5]:
		for z in [-0.17, 0.17]:
			it.box(Vector3(x, 0.26, z), Vector3(0.045, 0.6, 0.045), INK, 0.0)
	for z in [-0.21, 0.21]:
		it.box(Vector3(0, 0.62, z), Vector3(1.16, 0.24, 0.035), INK, 0.0)
	for x in [-0.58, 0.58]:
		it.box(Vector3(x, 0.62, 0), Vector3(0.035, 0.24, 0.45), INK, 0.0)
	it.box(Vector3(0, 0.6, 0), Vector3(1.12, 0.06, 0.4), Color("8f4a3c"), 0.0)
	for i in 6:
		var x := -0.45 + i * 0.18
		it.box(Vector3(x, 0.755, 0), Vector3(0.018, 0.018, 0.66), STEEL, 0.0)
		for j in 3:
			it.box(Vector3(x, 0.765, -0.12 + j * 0.12), Vector3(0.095, 0.08, 0.1), [Color("a8694a"), Color("94583e"), ROSE][(i + j) % 3], 0.02)
	return it

static func radio() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.2, 0), Vector3(0.72, 0.36, 0.2), ROSE, 0.035)
	for x in [-0.22, 0.22]:
		it.drum(Vector3(x, 0.18, 0.09), 0.115, 0.03, INK, 12, Basis(Vector3.RIGHT, PI * 0.5))
		it.drum(Vector3(x, 0.18, 0.1), 0.05, 0.04, STEEL, 10, Basis(Vector3.RIGHT, PI * 0.5))
	it.pipe([Vector3(-0.3, 0.37, 0), Vector3(-0.28, 0.5, 0), Vector3(0.28, 0.5, 0), Vector3(0.3, 0.37, 0)], 0.022, CREAM, 6)
	it.pipe([Vector3(0.3, 0.38, -0.05), Vector3(0.52, 0.86, -0.08)], 0.01, STEEL, 4)
	return it

static func ball() -> Forge:
	var it := Forge.new()
	var sides := 12
	var tones := [ROSE, CREAM, TEAL, CREAM, SUN, CREAM]
	it.frame = Transform3D(Basis(Vector3.RIGHT, 0.6) * Basis(Vector3.BACK, 0.4), Vector3(0, 0.3, 0))
	for r in 8:
		for i in sides:
			var square := PackedVector3Array()
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var up := PI * (r + corner.y) / 8.0
				var turn := TAU * (i + corner.x) / sides
				square.append(Vector3(sin(up) * sin(turn), -cos(up), sin(up) * cos(turn)) * 0.32)
			it.facet(square, square, CREAM if r in [0, 7] else tones[i / 2])
	return it

static func ring() -> Forge:
	var it := Forge.new()
	lifebuoy(it, Transform3D(Basis.IDENTITY, Vector3(0, 0.13, 0)), 0.38, 0.14, TEAL)
	return it

## A castle of snow, with the bucket and the spade that made it.
static func castle() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.1, 0), Vector3(0.9, 0.24, 0.8), SNOW_SHADE, 0.05)
	for x in [-0.36, 0.36]:
		for z in [-0.3, 0.3]:
			it.lathe(Vector3(x, 0, z), [Vector2(0.19, 0), Vector2(0.15, 0.42), Vector2(0.17, 0.43), Vector2(0.17, 0.5), Vector2(0, 0.5)], SNOW, 10)
	it.lathe(Vector3(0, 0.2, 0), [Vector2(0.24, 0), Vector2(0.19, 0.46), Vector2(0.22, 0.47), Vector2(0.22, 0.56), Vector2(0, 0.56)], SNOW, 12)
	it.box(Vector3(0, 0.12, 0.41), Vector3(0.18, 0.2, 0.03), INK, 0.0)
	it.pipe([Vector3(0, 0.74, 0), Vector3(0, 1.05, 0)], 0.014, WOOD, 4)
	it.flat([Vector3(0, 1.05, 0.0), Vector3(0, 0.88, 0.0), Vector3(0.24, 0.965, 0.0)], Vector3.BACK, ROSE)
	it.lathe(Vector3(0.82, 0.0, 0.3), [Vector2(0.12, 0), Vector2(0.17, 0.27), Vector2(0.15, 0.27), Vector2(0.12, 0.08), Vector2(0, 0.08)], ROSE, 12, Basis(Vector3.BACK, -1.2))
	it.box(Vector3(0.66, 0.05, 0.62), Vector3(0.44, 0.035, 0.05), SUN, 0.0, Basis(Vector3.UP, 0.5))
	it.box(Vector3(0.44, 0.05, 0.74), Vector3(0.18, 0.03, 0.15), SUN, 0.0, Basis(Vector3.UP, 0.5))
	return it

## Felt boots, taken off for the sand.
static func boots() -> Forge:
	var it := Forge.new()
	for x in [-0.13, 0.13]:
		it.lathe(Vector3(x, 0.0, -0.04), [Vector2(0.11, 0), Vector2(0.1, 0.38), Vector2(0.075, 0.38), Vector2(0, 0.3)], Color("8d8a8c"), 10)
		it.box(Vector3(x, 0.08, 0.1), Vector3(0.2, 0.16, 0.32), Color("8d8a8c"), 0.06)
	return it

static func sandals() -> Forge:
	var it := Forge.new()
	for x in [-0.12, 0.14]:
		var turn := Basis(Vector3.UP, x * 2.2)
		it.box(Vector3(x, 0.03, x), Vector3(0.16, 0.045, 0.38), TEAL, 0.015, turn)
		it.pipe([Vector3(x - 0.07, 0.05, x + 0.02), Vector3(x, 0.1, x - 0.1), Vector3(x + 0.07, 0.05, x + 0.02)], 0.018, CREAM, 5)
	return it

static func sign_post() -> Forge:
	var it := Forge.new()
	for x in [-0.5, 0.5]:
		it.box(Vector3(x, 0.45, -0.04), Vector3(0.09, 1.2, 0.09), WOOD_DARK, 0.015)
	it.box(Vector3(0, 0.86, 0.02), Vector3(1.5, 0.52, 0.07), WOOD, 0.025)
	it.box(Vector3(0, 1.14, 0.02), Vector3(1.54, 0.07, 0.14), SNOW, 0.03)
	return it

static func logs() -> Forge:
	var it := Forge.new()
	for i in 6:
		var at := Vector3([-0.26, 0.0, 0.26, -0.13, 0.13, 0.0][i], [0.13, 0.13, 0.13, 0.35, 0.35, 0.57][i], 0)
		it.drum(Vector3(-0.6, at.y, at.x), 0.13, 1.2, WOOD_DARK if i % 2 else WOOD_DARK.lightened(0.08), 8, Basis(Vector3.BACK, -PI * 0.5), 0.01)
		for x in [-0.61, 0.6]:
			it.drum(Vector3(x, at.y, at.x), 0.1, 0.012, CREAM.darkened(0.1), 8, Basis(Vector3.BACK, -PI * 0.5), 0.0)
	it.box(Vector3(0, 0.71, 0), Vector3(1.1, 0.07, 0.24), SNOW, 0.03)
	return it

static func sled() -> Forge:
	var it := Forge.new()
	for x in [-0.24, 0.24]:
		it.pipe([Vector3(x, 0.03, 0.62), Vector3(x, 0.03, -0.5), Vector3(x, 0.12, -0.66), Vector3(x, 0.27, -0.66)], 0.025, STEEL, 6)
		for z in [-0.3, 0.4]:
			it.box(Vector3(x, 0.12, z), Vector3(0.04, 0.2, 0.04), STEEL, 0.0)
	for i in 4:
		it.box(Vector3(-0.21 + i * 0.14, 0.24, 0.02), Vector3(0.11, 0.04, 1.16), [ROSE, CREAM, TEAL, CREAM][i], 0.01)
	return it
