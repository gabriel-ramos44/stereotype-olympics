extends RefCounted
## Authoring only. Shapes of the pirate bay: boats, gold, rocks, village, pier, freighter and palms.
const Clay = preload("res://tools/build_pirate_clay.gd")
const TIMBER := Color("a8713f")
const DARK_TIMBER := Color("6d4327")
const PALE_TIMBER := Color("c99c66")
const IRON := Color("3b434d")
const GOLD := Color("ffbe2e")
## A colour with zero alpha ignores the paint of the player.
const CREAM := Color(0.97, 0.90, 0.76, 0.0)
const HULL_Z := [2.7, 1.8, 0.6, -0.6, -1.6, -2.4, -3.0, -3.45]
const HULL_WIDE := [1.10, 1.20, 1.25, 1.21, 1.03, 0.72, 0.38, 0.05]
const HULL_TOP := [0.95, 0.92, 0.91, 0.94, 1.02, 1.15, 1.28, 1.42]
const HULL_KEEL := [-0.45, -0.5, -0.52, -0.5, -0.45, -0.32, -0.08, 0.35]

func small() -> Array:
	return [["boat", boat()], ["cannon", cannon()], ["chest", chest()], ["treasure_base", treasure_base()], ["treasure_gold", treasure_gold()], ["crown", crown()], ["coin", coin()]]

static func bare(color: Color) -> Color:
	return Color(color, 0.0)

func hull(clay: Clay, side: Color, low: Color, stripe: Color, inside: Color) -> void:
	var outer := []
	var inner := []
	for i in HULL_Z.size():
		var wide: float = HULL_WIDE[i]
		var top: float = HULL_TOP[i]
		var keel: float = HULL_KEEL[i]
		var z: float = HULL_Z[i]
		var rake := 0.0 if i < 4 else 0.28 * (i - 3)
		var ring := []
		for p in [[1.0, 0.0], [0.99, 0.2], [0.965, 0.31], [0.78, 0.7], [0.0, 1.0], [-0.78, 0.7], [-0.965, 0.31], [-0.99, 0.2], [-1.0, 0.0]]:
			ring.append(Vector3(wide * p[0], lerpf(top, keel, p[1]), z + rake * p[1]))
		outer.append(ring)
		var floor_wide := maxf(0.02, wide * 0.8 - 0.08)
		var floor_y := maxf(0.40, keel + 0.5)
		inner.append([Vector3(maxf(0.01, wide - 0.09), top, z), Vector3(floor_wide, floor_y, z + rake * 0.4), Vector3(-floor_wide, floor_y, z + rake * 0.4), Vector3(-maxf(0.01, wide - 0.09), top, z)])
	clay.finish = Clay.WOOD
	clay.loft(outer, [side, stripe, side, low, low, side, stripe, side], false)
	clay.loft(inner, [bare(inside), bare(inside.darkened(0.12)), bare(inside)], false, true)
	clay.face(outer[0], Vector3.BACK, side)

func rim(clay: Clay, color: Color) -> void:
	for s in [-1.0, 1.0]:
		for i in HULL_Z.size() - 1:
			clay.beam(Vector3(s * (HULL_WIDE[i] - 0.03), HULL_TOP[i] + 0.03, HULL_Z[i] + 0.02), Vector3(s * (HULL_WIDE[i + 1] - 0.03), HULL_TOP[i + 1] + 0.03, HULL_Z[i + 1] - 0.02), Vector2(0.17, 0.12), color, 0.03)
	clay.box(Vector3(0, 0.93, 2.68), Vector3(2.3, 0.14, 0.18), color, 0.03)

## Work skiff with plain colours for the beach.
func skiff(clay: Clay, color: Color) -> void:
	hull(clay, color, Color("7b3f31"), CREAM, TIMBER)
	rim(clay, PALE_TIMBER)
	for z in [1.5, 0.1, -1.2]:
		clay.box(Vector3(0, 0.74, z), Vector3(2.0, 0.09, 0.36), PALE_TIMBER)
	clay.beam(Vector3(0.5, 0.86, 1.9), Vector3(0.3, 0.98, -1.7), Vector2(0.07, 0.07), DARK_TIMBER)

func boat() -> Mesh:
	var clay := Clay.new()
	clay.painted = true
	var white := Color(1, 1, 1)
	hull(clay, white, Color(0.45, 0.42, 0.45), CREAM, Color("b07c49"))
	rim(clay, white)
	# Ribs, benches and boards inside.
	clay.finish = Clay.WOOD
	for z in [2.05, 1.05, 0.0, -1.0]:
		for s in [-1.0, 1.0]:
			clay.beam(Vector3(s * 1.10, 0.90, z), Vector3(s * 0.88, 0.42, z), Vector2(0.09, 0.07), bare(DARK_TIMBER))
	for i in 5:
		clay.box(Vector3((i - 2) * 0.33, 0.45, 0.55), Vector3(0.30, 0.05, 3.5), bare(PALE_TIMBER.darkened(0.06 * (i % 2))), 0.015)
	clay.box(Vector3(0, 0.76, 1.95), Vector3(2.12, 0.09, 0.42), white)
	clay.box(Vector3(0, 0.78, -0.25), Vector3(2.2, 0.09, 0.34), white)
	# Foredeck with the base of the cannon.
	clay.face([Vector3(0.94, 1.02, -1.62), Vector3(0.64, 1.14, -2.4), Vector3(0.32, 1.26, -3.0), Vector3(0, 1.36, -3.3), Vector3(-0.32, 1.26, -3.0), Vector3(-0.64, 1.14, -2.4), Vector3(-0.94, 1.02, -1.62)], Vector3.UP, white)
	clay.box(Vector3(0, 0.62, -0.95), Vector3(0.72, 0.5, 0.72), bare(DARK_TIMBER), 0.05)
	clay.finish = Clay.METAL
	clay.tube(Vector3(0, 0.84, -0.95), Vector3(0, 0.98, -0.95), 0.34, 0.28, bare(IRON), 12)
	# Outboard engine with its tiller.
	clay.box(Vector3(0, 0.84, 2.84), Vector3(0.42, 0.52, 0.2), bare(IRON), 0.04)
	clay.box(Vector3(0, 0.0, 3.0), Vector3(0.2, 1.3, 0.26), bare(IRON), 0.05)
	clay.finish = Clay.PLAIN
	clay.box(Vector3(0, 1.28, 3.0), Vector3(0.60, 0.50, 0.74), white, 0.12)
	clay.box(Vector3(0, 1.03, 3.0), Vector3(0.64, 0.10, 0.78), CREAM, 0.03)
	clay.box(Vector3(0, 1.56, 3.0), Vector3(0.38, 0.08, 0.48), bare(Color("2c3440")), 0.03)
	clay.beam(Vector3(0.05, 1.18, 2.7), Vector3(0.22, 1.24, 1.9), Vector2(0.07, 0.07), bare(Color("2c3440")))
	# Fuel can, rope and a small chest as cargo.
	clay.box(Vector3(-0.72, 0.68, 1.35), Vector3(0.34, 0.44, 0.24), bare(Color("c6452f")), 0.05)
	clay.tube(Vector3(-0.72, 0.9, 1.35), Vector3(-0.72, 0.98, 1.35), 0.05, 0.05, bare(IRON), 8)
	for i in 3:
		clay.tube(Vector3(0.66, 0.48 + i * 0.07, 1.25), Vector3(0.66, 0.55 + i * 0.07, 1.25), 0.27 - i * 0.02, 0.27 - i * 0.02, bare(Color("dcb879")), 12)
	clay.finish = Clay.WOOD
	clay.box(Vector3(0.64, 0.62, 0.4), Vector3(0.44, 0.34, 0.6), bare(DARK_TIMBER), 0.03)
	# A pennant in the colour of the player.
	clay.tube(Vector3(-0.92, 0.9, 2.45), Vector3(-0.92, 2.55, 2.45), 0.035, 0.025, bare(PALE_TIMBER), 6)
	clay.finish = Clay.PLAIN
	for s in [-1.0, 1.0]:
		clay.face([Vector3(-0.92 + s * 0.006, 2.5, 2.48), Vector3(-0.92 + s * 0.006, 1.98, 2.48), Vector3(-0.80 + s * 0.006, 2.16, 3.42)], Vector3.RIGHT * s, white)
	return clay.mesh()

## Points to -Z from its pivot.
func cannon() -> Mesh:
	var clay := Clay.new()
	clay.finish = Clay.METAL
	var bronze := Color("54504a")
	clay.tube(Vector3(0, 0, 0.42), Vector3(0, 0, 0.26), 0.14, 0.31, bronze, 14)
	clay.tube(Vector3(0, 0, 0.26), Vector3(0, 0, -0.35), 0.31, 0.27, bronze, 14)
	clay.tube(Vector3(0, 0, -0.35), Vector3(0, 0, -1.35), 0.24, 0.185, bronze, 14, false)
	clay.tube(Vector3(0, 0, -1.35), Vector3(0, 0, -1.52), 0.25, 0.27, bronze.lightened(0.1), 14, false)
	clay.tube(Vector3(0, 0, -1.521), Vector3(0, 0, -1.522), 0.27, 0.16, bronze.lightened(0.2), 14, false)
	clay.tube(Vector3(0, 0, -1.50), Vector3(0, 0, -1.515), 0.17, 0.17, Color("0d0f12"), 14)
	clay.finish = Clay.GOLD
	for z in [-0.34, -0.9]:
		clay.tube(Vector3(0, 0, z), Vector3(0, 0, z - 0.09), 0.29 + z * 0.03, 0.29 + z * 0.03, Color("d79a3a"), 14)
	clay.tube(Vector3(0, 0, 0.4), Vector3(0, 0, 0.54), 0.1, 0.07, Color("d79a3a"), 10)
	clay.finish = Clay.METAL
	for s in [-1.0, 1.0]:
		clay.box(Vector3(s * 0.34, -0.14, -0.08), Vector3(0.08, 0.42, 0.24), IRON)
	clay.box(Vector3(0, -0.34, -0.08), Vector3(0.76, 0.08, 0.3), IRON)
	return clay.mesh()

func coins(clay: Clay, centre: Vector3, spread: Vector3, amount: int, size: float) -> void:
	clay.finish = Clay.GOLD
	for i in amount:
		var out := sqrt(clay.rng.randf())
		var angle := clay.rng.randf() * TAU
		var at := centre + Vector3(cos(angle) * out * spread.x, spread.y * (1.0 - out * out), sin(angle) * out * spread.z)
		var tip := Vector3(clay.rng.randf_range(-0.6, 0.6), 1.0, clay.rng.randf_range(-0.6, 0.6)).normalized()
		clay.tube(at, at + tip * size * 0.28, size, size, GOLD.lightened(clay.rng.randf() * 0.25), 8)

func mound(clay: Clay, centre: Vector3, spread: Vector3, sides := 14) -> void:
	clay.finish = Clay.GOLD
	var rings := []
	for i in 6:
		var t := i / 5.0
		var ring := []
		for k in sides:
			var angle := TAU * k / sides
			var wide := cos(t * PI * 0.5) * (1.0 + 0.09 * sin(k * 2.7 + i)) + 0.01
			ring.append(centre + Vector3(cos(angle) * spread.x * wide, spread.y * sin(t * PI * 0.5), sin(angle) * spread.z * wide))
		rings.append(ring)
	clay.loft(rings, [GOLD.darkened(0.12)], true)

## Open chest on a raft, so the gold shows from afar.
func chest() -> Mesh:
	var clay := Clay.new()
	clay.finish = Clay.WOOD
	for i in 4:
		clay.box(Vector3(0, -0.22, (i - 1.5) * 0.42), Vector3(2.15 - 0.16 * (i % 2), 0.16, 0.38), PALE_TIMBER.darkened(0.07 * (i % 3)), 0.03)
	for s in [-1.0, 1.0]:
		clay.box(Vector3(s * 0.72, -0.09, 0), Vector3(0.18, 0.1, 1.62), DARK_TIMBER)
	var wood := Color("93522a")
	clay.box(Vector3(0, 0.28, 0.5), Vector3(1.56, 0.66, 0.09), wood, 0.02)
	clay.box(Vector3(0, 0.28, -0.5), Vector3(1.56, 0.66, 0.09), wood, 0.02)
	for s in [-1.0, 1.0]:
		clay.box(Vector3(s * 0.74, 0.28, 0), Vector3(0.09, 0.66, 1.0), wood, 0.02)
	clay.finish = Clay.GOLD
	for x in [-0.56, 0.56]:
		for s in [-1.0, 1.0]:
			clay.box(Vector3(x, 0.28, s * 0.555), Vector3(0.15, 0.68, 0.04), GOLD.darkened(0.1), 0.01)
	for s in [-1.0, 1.0]:
		clay.box(Vector3(0, 0.44, s * 0.57), Vector3(0.26, 0.28, 0.07), GOLD, 0.03)
		clay.box(Vector3(s * 0.8, 0.36, 0), Vector3(0.05, 0.12, 0.4), GOLD.darkened(0.1), 0.01)
	# No lid: the heap has to show from every side.
	mound(clay, Vector3(0, 0.5, 0), Vector3(0.68, 0.56, 0.44), 10)
	coins(clay, Vector3(0, 0.5, 0), Vector3(0.66, 0.56, 0.42), 30, 0.17)
	coins(clay, Vector3(0, -0.02, -0.05), Vector3(0.98, 0.0, 0.74), 7, 0.13)
	return clay.mesh()

## Broken deck of an old ship that carries the big treasure.
func treasure_base() -> Mesh:
	var clay := Clay.new()
	clay.finish = Clay.WOOD
	for i in 9:
		var z := (i - 4) * 0.5
		var long := 2.0 * sqrt(maxf(0.3, 5.3 - z * z)) * (0.92 + 0.08 * sin(i * 2.3))
		clay.box(Vector3(0.1 * sin(i * 3.1), 0.14, z), Vector3(long, 0.2, 0.46), TIMBER.darkened(0.08 * (i % 3)), 0.04)
	for x in [-1.2, 1.2]:
		clay.box(Vector3(x, -0.1, 0), Vector3(0.26, 0.3, 4.2), DARK_TIMBER, 0.05)
	# Curved ribs of the hull around it.
	for s in [-1.0, 1.0]:
		for z in [-1.1, 0.0, 1.1]:
			var a := Vector3(s * 1.95, 0.0, z)
			var b := Vector3(s * 2.18, 0.8, z)
			clay.beam(a, b, Vector2(0.2, 0.2), DARK_TIMBER, 0.04)
			clay.beam(b, Vector3(s * 2.08, 1.45 - 0.2 * absf(z), z), Vector2(0.17, 0.17), DARK_TIMBER, 0.04)
	# Two chests against the heap.
	for place in [[Vector3(-1.1, 0.5, -1.15), 0.4], [Vector3(1.2, 0.5, 0.95), -2.5]]:
		clay.frame = Transform3D(Basis(Vector3.UP, place[1]), place[0])
		clay.finish = Clay.WOOD
		clay.box(Vector3.ZERO, Vector3(1.15, 0.6, 0.75), Color("93522a"), 0.03)
		clay.tube(Vector3(-0.57, 0.28, 0), Vector3(0.57, 0.28, 0), 0.375, 0.375, Color("a5602f"), 14)
		clay.finish = Clay.GOLD
		for x in [-0.38, 0.38]:
			clay.box(Vector3(x, 0, 0), Vector3(0.12, 0.63, 0.79), GOLD.darkened(0.1), 0.01)
			clay.tube(Vector3(x - 0.06, 0.28, 0), Vector3(x + 0.06, 0.28, 0), 0.40, 0.40, GOLD.darkened(0.1), 14)
		clay.box(Vector3(0, 0.18, -0.40), Vector3(0.2, 0.24, 0.07), GOLD, 0.03)
	return clay.mesh()

## Its height follows what is left.
func treasure_gold() -> Mesh:
	var clay := Clay.new()
	mound(clay, Vector3.ZERO, Vector3(1.85, 1.66, 1.7), 20)
	coins(clay, Vector3(0, -0.02, 0), Vector3(1.9, 1.74, 1.75), 210, 0.27)
	# Goblets and a few gems for other colours.
	for place in [Vector3(0.5, 1.45, -0.7), Vector3(-0.75, 1.3, 0.55)]:
		clay.tube(place, place + Vector3.UP * 0.08, 0.17, 0.05, GOLD, 10)
		clay.tube(place + Vector3.UP * 0.08, place + Vector3.UP * 0.26, 0.04, 0.05, GOLD, 8)
		clay.tube(place + Vector3.UP * 0.26, place + Vector3.UP * 0.52, 0.1, 0.19, GOLD.lightened(0.2), 10)
	var gems := [Color("e0413f"), Color("25b6a4"), Color("3f7fe0")]
	clay.finish = Clay.PLAIN
	for i in 9:
		var angle := i * 2.4
		var out := 0.35 + 0.12 * i
		var at := Vector3(cos(angle) * out * 1.25, 1.75 * sqrt(maxf(0.05, 1.0 - out * out * 0.42)) + 0.04, sin(angle) * out * 1.15)
		clay.tube(at, at + Vector3.UP * 0.12, 0.16, 0.10, gems[i % 3], 6)
		clay.tube(at, at - Vector3.UP * 0.16, 0.16, 0.01, gems[i % 3], 6)
	return clay.mesh()

func crown() -> Mesh:
	var clay := Clay.new()
	clay.finish = Clay.GOLD
	var low := []
	var high := []
	for k in 20:
		var angle := TAU * k / 20.0
		var out := Vector3(cos(angle), 0, sin(angle))
		low.append(out * 0.52 - Vector3.UP * 0.25)
		high.append(out * (0.62 if k % 4 else 0.74) + Vector3.UP * ([0.48, 0.16, 0.02, 0.16][k % 4]))
	clay.loft([low, high], [GOLD], true, false, true)
	clay.loft([low, high], [GOLD.darkened(0.25)], true, true, true)
	clay.tube(Vector3(0, -0.28, 0), Vector3(0, -0.14, 0), 0.58, 0.60, GOLD.lightened(0.2), 20, false)
	for k in 5:
		var angle := TAU * k / 5.0
		var tip := Vector3(cos(angle) * 0.74, 0.5, sin(angle) * 0.74)
		clay.tube(tip - Vector3.UP * 0.02, tip + Vector3.UP * 0.14, 0.09, 0.06, Color("e0413f"), 8)
	return clay.mesh()

func coin() -> Mesh:
	var clay := Clay.new()
	clay.finish = Clay.GOLD
	clay.tube(Vector3(0, 0, -0.05), Vector3(0, 0, 0.05), 0.26, 0.26, GOLD, 12)
	return clay.mesh()

## Blocks with nearly upright sides: what is seen is what stops a shot.
func sea_rock(radius: float, height: float, shape: int) -> Mesh:
	var clay := Clay.new()
	clay.rng.seed = 300 + shape * 7
	var dice := clay.rng
	var blocks := 7 if radius > 4.0 else (6 if radius > 2.5 else 5)
	var columns := []
	var turn := dice.randf() * TAU
	for b in blocks:
		var first := turn + TAU * (b + dice.randf_range(-0.16, 0.16)) / blocks
		columns.append({"from": first, "ledge": dice.randf_range(0.28, 0.5), "upper": dice.randf_range(0.62, 0.82), "top": dice.randf_range(0.86, 1.06), "step": dice.randf_range(0.05, 0.12), "second": dice.randf_range(0.05, 0.12), "out": dice.randf_range(0.97, 1.04)})
	var rings := [[], [], [], [], [], [], [], []]
	for b in blocks:
		var block: Dictionary = columns[b]
		var next: float = columns[(b + 1) % blocks].from + (TAU if b == blocks - 1 else 0.0)
		# Three faces per block, and a narrow cleft before the next one.
		for part in [0.06, 0.36, 0.68, 0.94]:
			var angle: float = lerpf(block.from, next, part)
			var bulge: float = block.out * (0.96 if part < 0.1 or part > 0.9 else 1.0) + dice.randf_range(-0.012, 0.012)
			var out := Vector3(cos(angle), 0, sin(angle)) * radius
			var w1: float = bulge - block.step
			var w2: float = w1 - block.second
			var tilt := dice.randf_range(-0.015, 0.015) * height
			rings[0].append(out * bulge * 1.07 - Vector3.UP * 1.6)
			rings[1].append(out * bulge * 1.0 + Vector3.UP * 0.05 * height)
			rings[2].append(out * (bulge - 0.015) + Vector3.UP * (block.ledge * height + tilt))
			rings[3].append(out * w1 + Vector3.UP * (block.ledge * height + 0.10 + tilt))
			rings[4].append(out * (w1 - 0.015) + Vector3.UP * (block.upper * height + tilt))
			rings[5].append(out * w2 + Vector3.UP * (block.upper * height + 0.10 + tilt))
			rings[6].append(out * (w2 - 0.03) + Vector3.UP * (block.top * height - 0.12 + tilt))
			rings[7].append(out * (w2 - 0.12) + Vector3.UP * (block.top * height + 0.05 + tilt))
	clay.loft(rings, [Color.WHITE], true, false, true)
	var middle := Vector3.ZERO
	for point in rings[7]:
		middle += point / rings[7].size()
	for k in rings[7].size():
		clay.face([middle, rings[7][k], rings[7][(k + 1) % rings[7].size()]], Vector3.UP, Color.WHITE)
	return clay.mesh()

func palm(shape: int) -> Mesh:
	var clay := Clay.new()
	clay.finish = Clay.WOOD
	var lean := -1.5 if shape == 0 else -0.8
	var tall := 6.2 if shape == 0 else 5.2
	var previous := Vector3(0, -0.4, 0)
	for i in range(1, 10):
		var t := i / 9.0
		var next := Vector3(0.25 * sin(t * 2.0 + shape), tall * t, lean * t * t)
		clay.tube(previous, next, lerpf(0.27, 0.15, t) * 0.86, lerpf(0.27, 0.15, t) * 1.12, Color("8d6a47").darkened(0.08 * (i % 2)), 8, false)
		previous = next
	clay.finish = Clay.PLAIN
	for k in 3:
		var angle := k * 2.1
		var at := previous + Vector3(cos(angle) * 0.22, -0.2, sin(angle) * 0.22)
		clay.tube(at + Vector3.UP * 0.14, at - Vector3.UP * 0.16, 0.16, 0.1, Color("7a5230"), 7)
	for k in 11:
		frond(clay, previous, TAU * k / 11.0 + 0.3 * sin(k * 3.0), 2.9 + 0.5 * sin(k * 2.0), 0.55 if k % 2 else 0.15, Color("7f8a35") if k % 3 else Color("a08c3e"))
	return clay.mesh()

## Folded blade with notched edges, seen from both sides.
func frond(clay: Clay, from: Vector3, angle: float, long: float, rise: float, color: Color) -> void:
	var out := Vector3(cos(angle), 0, sin(angle))
	var side := Vector3(-out.z, 0, out.x)
	var spine := []
	for i in 10:
		var t := i / 9.0
		spine.append(from + out * long * t * (1.0 - 0.12 * t) + Vector3.UP * (rise * t * 2.0 - (1.5 + rise) * t * t * 1.25))
	for i in 9:
		var t := (i + 0.5) / 9.0
		var wide := 0.62 * sin(PI * clampf(t * 0.85 + 0.13, 0.0, 1.0))
		for s in [-1.0, 1.0]:
			var a: Vector3 = spine[i]
			var b: Vector3 = spine[i + 1]
			var tip: Vector3 = b + side * s * wide - Vector3.UP * wide * 0.45 + out * 0.22
			var root: Vector3 = a + side * s * wide * 0.5 - Vector3.UP * wide * 0.2 + out * 0.1
			for up in [Vector3.UP, Vector3.DOWN]:
				var tone: Color = color.lightened(0.08 * (i % 2)) if up == Vector3.UP else color.darkened(0.28)
				clay.face([a, root, tip], up, tone)
				clay.face([a, tip, b], up, tone)

func window(clay: Clay, at: Vector3, size: Vector2, door: Color) -> void:
	clay.finish = Clay.PLAIN
	clay.box(at, Vector3(size.x + 0.26, size.y + 0.26, 0.12), Color("f2e6cf"), 0.03)
	clay.box(at - Vector3(0, 0, 0.03), Vector3(size.x, size.y, 0.12), Color("2b3140"), 0.0)
	clay.box(at - Vector3(0, size.y * 0.5 + 0.16, 0.1), Vector3(size.x + 0.4, 0.1, 0.24), Color("d8c4a0"))
	clay.finish = Clay.WOOD
	for s in [-1.0, 1.0]:
		clay.box(at + Vector3(s * (size.x * 0.5 + 0.30), 0, -0.1), Vector3(0.46, size.y, 0.06), door, 0.02)
		for k in 4:
			clay.box(at + Vector3(s * (size.x * 0.5 + 0.30), (k - 1.5) * size.y * 0.23, -0.14), Vector3(0.36, 0.05, 0.04), door.darkened(0.2), 0.0)

## The front looks to -Z.
func house(clay: Clay, kind: int, wall: Color, door: Color, index: int) -> void:
	var wide: float = [6.4, 5.4, 7.0, 5.0][kind]
	var deep: float = [5.2, 5.0, 5.4, 4.8][kind]
	var tall: float = [3.3, 4.9, 3.1, 3.5][kind]
	var front := -deep * 0.5
	clay.finish = Clay.PLAIN
	clay.box(Vector3(0, tall * 0.5 - 0.5, 0), Vector3(wide, tall + 1.0, deep), wall, 0.09)
	# Darker foot, where sand and rain reach.
	clay.box(Vector3(0, 0.0, 0), Vector3(wide + 0.14, 0.9, deep + 0.14), wall.darkened(0.28), 0.06)
	for s in [-1.0, 1.0]:
		clay.box(Vector3(0, tall + 0.2, s * (deep * 0.5 - 0.13)), Vector3(wide + 0.1, 0.46, 0.34), wall.lightened(0.12), 0.06)
		clay.box(Vector3(s * (wide * 0.5 - 0.13), tall + 0.2, 0), Vector3(0.34, 0.46, deep - 0.5), wall.lightened(0.12), 0.06)
	clay.finish = Clay.WOOD
	# Ends of the roof beams.
	for i in int(wide / 0.9):
		clay.box(Vector3(-wide * 0.5 + 0.55 + i * 0.9, tall - 0.28, front - 0.12), Vector3(0.15, 0.15, 0.4), DARK_TIMBER, 0.02)
	var door_x := -wide * 0.22 if index % 2 else wide * 0.18
	clay.finish = Clay.PLAIN
	clay.box(Vector3(door_x, 1.2, front - 0.03), Vector3(1.5, 2.45, 0.14), Color("f2e6cf"), 0.03)
	clay.finish = Clay.WOOD
	for s in [-1.0, 1.0]:
		clay.box(Vector3(door_x + s * 0.29, 1.15, front - 0.09), Vector3(0.55, 2.1, 0.1), door, 0.02)
	clay.box(Vector3(door_x, 0.05, front - 0.45), Vector3(1.7, 0.22, 0.8), wall.darkened(0.2), 0.04)
	window(clay, Vector3(door_x + (2.6 if index % 2 else -2.5), 1.75, front - 0.03), Vector2(0.9, 0.95), door)
	if kind == 1:
		for x in [-1.25, 1.25]:
			window(clay, Vector3(x, 3.75, front - 0.03), Vector2(0.75, 0.9), door)
	# Side windows, seen from the next house or the water.
	for s in [-1.0, 1.0]:
		clay.finish = Clay.PLAIN
		clay.box(Vector3(s * (wide * 0.5 + 0.02), tall * 0.58, 0.3), Vector3(0.1, 1.1, 1.0), Color("f2e6cf"), 0.03)
		clay.box(Vector3(s * (wide * 0.5 + 0.05), tall * 0.58, 0.3), Vector3(0.1, 0.84, 0.74), Color("2b3140"), 0.0)
	if kind in [0, 2]:
		awning(clay, Vector3(door_x + (0.9 if index % 2 else -0.9), 2.62, front), wide * 0.66, [Color("c9543c"), Color("2f8f8a"), Color("d9a13b")][index % 3])
	if kind in [0, 3]:
		# Water tank on the roof.
		clay.finish = Clay.PLAIN
		clay.tube(Vector3(wide * 0.24, tall, 0.8), Vector3(wide * 0.24, tall + 1.15, 0.8), 0.55, 0.55, Color("2f6f8a"), 14)
		clay.tube(Vector3(wide * 0.24, tall + 1.15, 0.8), Vector3(wide * 0.24, tall + 1.35, 0.8), 0.55, 0.2, Color("2f6f8a"), 14)
	if kind == 2:
		clay.finish = Clay.PLAIN
		clay.box(Vector3(-wide * 0.24, tall + 0.8, 0.5), Vector3(2.6, 1.7, 2.6), wall.lightened(0.05), 0.08)
	barrel(clay, Vector3(wide * 0.5 - 0.5, 0.4, front - 0.6), Color("3f7fa0") if index % 2 else Color("c6452f"))

## Corrugated sheet on two posts.
func awning(clay: Clay, at: Vector3, wide: float, color: Color) -> void:
	clay.finish = Clay.METAL
	var ribs := int(wide / 0.26)
	for i in ribs:
		var x := (i - (ribs - 1) * 0.5) * 0.26
		clay.beam(at + Vector3(x, 0.1, 0.1), at + Vector3(x, -0.38, -1.7), Vector2(0.24, 0.07 if i % 2 else 0.12), color if i % 2 else color.lightened(0.1), 0.0)
	clay.finish = Clay.WOOD
	for s in [-1.0, 1.0]:
		clay.beam(at + Vector3(s * (wide * 0.5 - 0.15), -0.42, -1.5), at + Vector3(s * (wide * 0.5 - 0.15), -3.2, -1.5), Vector2(0.13, 0.13), DARK_TIMBER)
	clay.beam(at + Vector3(-wide * 0.5, -0.44, -1.5), at + Vector3(wide * 0.5, -0.44, -1.5), Vector2(0.12, 0.12), DARK_TIMBER)

func barrel(clay: Clay, at: Vector3, color: Color) -> void:
	clay.finish = Clay.METAL
	clay.tube(at, at + Vector3.UP * 0.9, 0.31, 0.31, color, 14)
	for y in [0.02, 0.3, 0.58, 0.84]:
		clay.tube(at + Vector3.UP * y, at + Vector3.UP * (y + 0.05), 0.335, 0.335, color.darkened(0.15), 14)

func crate(clay: Clay, at: Vector3, size: float, turn: float) -> void:
	var basis := Basis(Vector3.UP, turn)
	clay.finish = Clay.WOOD
	clay.box(at + Vector3.UP * size * 0.5, Vector3.ONE * size * 0.94, TIMBER, 0.01, basis)
	for s in [-1.0, 1.0]:
		for t in [-1.0, 1.0]:
			clay.box(at + basis * Vector3(s * size * 0.45, size * 0.5, t * size * 0.45), Vector3(size * 0.13, size, size * 0.13), PALE_TIMBER, 0.015, basis)
			clay.box(at + basis * Vector3(0, size * (0.5 + s * 0.44), t * size * 0.46), Vector3(size * 0.8, size * 0.12, size * 0.1), PALE_TIMBER, 0.01, basis)

func fish_rack(clay: Clay) -> void:
	clay.finish = Clay.WOOD
	for s in [-1.0, 1.0]:
		clay.beam(Vector3(s * 1.5, -0.3, -0.35), Vector3(s * 1.5, 1.5, 0), Vector2(0.09, 0.09), DARK_TIMBER)
		clay.beam(Vector3(s * 1.5, -0.3, 0.35), Vector3(s * 1.5, 1.5, 0), Vector2(0.09, 0.09), DARK_TIMBER)
	clay.beam(Vector3(-1.8, 1.45, 0), Vector3(1.8, 1.45, 0), Vector2(0.08, 0.08), DARK_TIMBER)
	clay.finish = Clay.PLAIN
	for i in 9:
		var x := (i - 4) * 0.32
		var tone := Color("9db2b8") if i % 3 else Color("d08a68")
		clay.tube(Vector3(x, 1.38, 0), Vector3(x, 1.12, 0), 0.03, 0.10, tone, 6, false)
		clay.tube(Vector3(x, 1.12, 0), Vector3(x, 0.78, 0), 0.10, 0.02, tone, 6, false)

## From the edge of the water at z = 0 to the village, towards +Z.
func pier(clay: Clay) -> void:
	const LONG := 15.0
	const DECK := 1.15
	clay.finish = Clay.WOOD
	var boards := int(LONG / 0.42)
	for i in boards:
		clay.box(Vector3(0.05 * sin(i * 2.7), DECK, 0.25 + i * 0.42), Vector3(3.1 + 0.16 * sin(i * 4.1), 0.11, 0.385), PALE_TIMBER.darkened(0.05 + 0.12 * absf(sin(i * 1.9))), 0.02)
	for s in [-1.0, 1.0]:
		clay.box(Vector3(s * 1.2, DECK - 0.16, LONG * 0.5), Vector3(0.2, 0.22, LONG), DARK_TIMBER, 0.03)
		for i in 5:
			var z := 0.3 + i * 3.4
			clay.tube(Vector3(s * 1.45, -2.0, z), Vector3(s * 1.45, 1.75 if i < 4 else 1.2, z), 0.17, 0.15, TIMBER.darkened(0.1), 10)
			clay.tube(Vector3(s * 1.45, 1.32, z), Vector3(s * 1.45, 1.52, z), 0.19, 0.19, Color("dcb879"), 10, false)
	# Old tyres protect the head of the pier.
	clay.finish = Clay.PLAIN
	for x in [-0.8, 0.0, 0.8]:
		for k in 10:
			var a := TAU * k / 10.0
			var b := TAU * (k + 1) / 10.0
			clay.beam(Vector3(x + cos(a) * 0.27, 0.72 + sin(a) * 0.27, 0.0), Vector3(x + cos(b) * 0.27, 0.72 + sin(b) * 0.27, 0.0), Vector2(0.17, 0.16), Color("2a2d33"), 0.03)
	crate(clay, Vector3(-0.85, DECK + 0.05, 8.2), 0.8, 0.2)
	crate(clay, Vector3(-0.8, DECK + 0.05, 9.3), 0.7, -0.3)
	crate(clay, Vector3(-0.82, DECK + 0.85, 8.3), 0.55, 0.6)
	barrel(clay, Vector3(0.95, DECK + 0.05, 7.0), Color("3f7fa0"))
	barrel(clay, Vector3(0.9, DECK + 0.05, 10.4), Color("c6452f"))

func lighthouse(clay: Clay) -> void:
	clay.finish = Clay.PLAIN
	var cream := Color("f1e7d3")
	var red := Color("c24a36")
	clay.tube(Vector3(0, -3, 0), Vector3(0, 1.0, 0), 3.0, 2.8, Color("b9a58a"), 16)
	for i in 5:
		clay.tube(Vector3(0, 1.0 + i * 2.2, 0), Vector3(0, 3.2 + i * 2.2, 0), 1.95 - i * 0.16, 1.79 - i * 0.16, red if i % 2 else cream, 18, false)
	clay.tube(Vector3(0, 12.0, 0), Vector3(0, 12.3, 0), 1.9, 1.9, IRON, 18)
	for k in 12:
		var out := Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0)) * 1.75
		clay.beam(out + Vector3.UP * 12.3, out + Vector3.UP * 13.2, Vector2(0.07, 0.07), IRON, 0.0)
	clay.tube(Vector3(0, 13.15, 0), Vector3(0, 13.25, 0), 1.8, 1.8, IRON, 18, false)
	clay.finish = Clay.GOLD
	clay.tube(Vector3(0, 12.3, 0), Vector3(0, 14.2, 0), 0.95, 0.95, Color("ffe9a8"), 10, false)
	clay.finish = Clay.PLAIN
	clay.tube(Vector3(0, 14.2, 0), Vector3(0, 15.5, 0), 1.35, 0.1, red, 14)

## Old freighter on the sand bar. The bow points to -Z.
func freighter(clay: Clay) -> void:
	clay.finish = Clay.METAL
	var rust := Color("8f3b2b")
	var band := Color("2e4a5c")
	var outer := []
	for station in [[31.0, 3.6, 8.6, 1.5], [27.0, 5.3, 8.2, 0.0], [14.0, 5.9, 7.6, 0.0], [-8.0, 5.9, 7.6, 0.0], [-20.0, 5.0, 8.1, 0.0], [-27.0, 2.9, 9.2, 0.0], [-32.0, 0.2, 10.4, 0.0]]:
		var ring := []
		for p in [[1.0, 1.0], [0.99, 0.84], [0.97, 0.45], [0.86, 0.12], [0.55, 0.0], [-0.55, 0.0], [-0.86, 0.12], [-0.97, 0.45], [-0.99, 0.84], [-1.0, 1.0]]:
			ring.append(Vector3(station[1] * p[0], lerpf(station[3], station[2], p[1]), station[0] + (1.0 - p[1]) * (3.5 if station[0] < -25.0 else 0.0)))
		outer.append(ring)
	clay.loft(outer, [Color("e8dcc4"), band, rust, rust, rust, rust, rust, band, Color("e8dcc4")], false)
	clay.face(outer[0], Vector3.BACK, band)
	var deck := []
	for ring in outer:
		deck.append(ring[0] - Vector3.UP * 1.0)
	for i in range(outer.size() - 1, -1, -1):
		deck.append(outer[i][9] - Vector3.UP * 1.0)
	for i in outer.size() - 1:
		clay.face([outer[i][0] - Vector3.UP, outer[i + 1][0] - Vector3.UP, outer[i + 1][9] - Vector3.UP, outer[i][9] - Vector3.UP], Vector3.UP, Color("7d5140"))
	# Bridge at the stern.
	var white := Color("e9dfc9")
	for floor in 3:
		var y := 7.4 + floor * 2.5
		clay.box(Vector3(0, y + 1.25, 23.0), Vector3(9.6 - floor * 0.9, 2.5, 7.0 - floor * 1.1), white, 0.1)
		clay.box(Vector3(0, y + 2.5, 23.0), Vector3(10.2 - floor * 0.9, 0.16, 7.7 - floor * 1.1), white.darkened(0.2), 0.04)
		for s in [-1.0, 1.0]:
			for k in 4:
				clay.box(Vector3(s * (4.82 - floor * 0.45), y + 1.5, 20.9 + k * 1.3), Vector3(0.08, 0.8, 0.7), Color("27323f"), 0.0)
		for k in 6:
			clay.box(Vector3((k - 2.5) * 1.35, y + 1.5, 19.48 + floor * 0.55), Vector3(0.85, 0.8, 0.08), Color("27323f"), 0.0)
	clay.tube(Vector3(0, 14.5, 25.0), Vector3(0, 18.5, 25.4), 1.3, 1.1, rust, 14)
	clay.tube(Vector3(0, 16.6, 25.2), Vector3(0, 17.5, 25.3), 1.27, 1.22, white, 14, false)
	# Containers, some of them slipped.
	var colors := [Color("c9543c"), Color("2f8f8a"), Color("d9a13b"), Color("4a6f92"), Color("b8b0a0")]
	var place := 0
	for row in 4:
		for column in 3:
			for level in (2 if (row * 3 + column) % 4 else 1):
				var turn := 0.16 if (row + column + level) % 5 == 0 else 0.0
				container(clay, Vector3((column - 1) * 2.9, 6.75 + level * 2.7, 13.5 - row * 7.2), colors[place % 5], turn)
				place += 1
	# Crane masts.
	for z in [9.9, -14.5]:
		clay.tube(Vector3(0, 6.5, z), Vector3(0, 17.0, z), 0.42, 0.3, white, 10)
		clay.beam(Vector3(0, 9.0, z), Vector3(3.4, 15.5, z - 6.5), Vector2(0.35, 0.35), Color("d9a13b"))
		clay.beam(Vector3(0, 16.8, z), Vector3(3.4, 15.5, z - 6.5), Vector2(0.06, 0.06), IRON, 0.0)
	clay.tube(Vector3(0, 9.0, -28.0), Vector3(0, 13.5, -28.0), 0.2, 0.12, white, 8)

func container(clay: Clay, at: Vector3, color: Color, turn: float) -> void:
	var basis := Basis(Vector3.UP, turn)
	clay.box(at + Vector3.UP * 1.3, Vector3(2.5, 2.5, 6.4), color, 0.04, basis)
	for k in 11:
		for s in [-1.0, 1.0]:
			clay.box(at + basis * Vector3(s * 1.27, 1.3, (k - 5) * 0.56), Vector3(0.08, 2.1, 0.24), color.lightened(0.07), 0.0, basis)
	for y in [0.1, 2.5]:
		for s in [-1.0, 1.0]:
			clay.box(at + basis * Vector3(s * 1.25, y, 0), Vector3(0.16, 0.18, 6.5), color.darkened(0.2), 0.0, basis)
