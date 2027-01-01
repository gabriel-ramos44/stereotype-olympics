extends RefCounted
## Scenery of the factory hall. Each piece is one mesh, placed many times by scripts/prototypes/factory/hall.gd.
const Forge = preload("res://tools/build_factory_forge.gd")
const Goods = preload("res://tools/build_factory_goods.gd")
const CARTON := Color("c39a6c")
const CARTON_DARK := Color("a87f54")
const TAPE := Color("ead9b4")
const ORANGE := Color("cf7f4e")
const BLUE := Color("6f8aa3")
const TEAL := Color("4f8f8a")
const CREAM := Color("ece0c8")
const STEEL := Color("9aa7b3")
const DARK := Color("59687d")
const INK := Color("3d4a5f")
const YELLOW := Color("e3b04c")
const WOOD := Color("ab8157")
const ROSE := Color("c27a74")

static func all() -> Dictionary:
	return {
		"rack_shoes": rack(0), "rack_bags": rack(1), "rack_mixed": rack(2),
		"line": line(0), "line_b": line(1), "line_end": line_end(), "moulder": moulder(), "stacker": stacker(0), "stacker_low": stacker(1),
		"drums": drums(), "rolls": rolls(), "crate_bags": crate(2), "crate_glasses": crate(4), "crate_shoes": crate(0),
		"trolley": trolley(), "forklift": forklift(), "desk": desk(), "compressor": compressor(),
		"grate": grate(), "cone": cone(), "bollard": bollard(), "stool": stool(),
		"wall": wall(0), "wall_window": wall(1), "wall_pipes": wall(2), "roller_door": roller_door(), "poster_0": poster(0), "poster_1": poster(1), "poster_2": poster(2), "poster_3": poster(3), "poster_4": poster(4),
	}

static func carton(it: Forge, at: Vector3, size: Vector3, color := CARTON, turn := 0.0) -> void:
	var kept := it.frame
	it.frame = it.frame * Transform3D(Basis(Vector3.UP, turn), at + Vector3.UP * size.y * 0.5)
	it.box(Vector3.ZERO, size, color, 0.02)
	it.box(Vector3(0, size.y * 0.5, 0), Vector3(minf(0.09, size.x * 0.2), 0.01, size.z + 0.004), TAPE, 0.0)
	for s in [-1.0, 1.0]:
		it.box(Vector3(0, size.y * 0.5 - 0.05, s * size.z * 0.5), Vector3(minf(0.09, size.x * 0.2), 0.10, 0.008), TAPE, 0.0)
	it.box(Vector3(size.x * 0.26, -size.y * 0.12, size.z * 0.5), Vector3(size.x * 0.2, size.y * 0.26, 0.008), CREAM, 0.0)
	it.frame = kept

static func product(it: Forge, kind: int, at: Vector3, turn := 0.0, size := 1.0) -> void:
	var goods: Forge = Goods.product(kind)
	it.append(goods, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at + Vector3.UP * 0.24 * size))

static func rack(stock: int) -> Forge:
	var it := Forge.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 30 + stock
	for x in [-1.5, 0.0, 1.5]:
		for z in [-0.42, 0.42]:
			it.box(Vector3(x, 0.95, z), Vector3(0.09, 1.9, 0.09), BLUE, 0.015)
			it.box(Vector3(x, 0.02, z), Vector3(0.18, 0.04, 0.18), DARK, 0.01)
		it.box(Vector3(x, 1.0, 0), Vector3(0.04, 0.05, 0.9), BLUE, 0.0, Basis(Vector3.RIGHT, 0.75))
	var levels := [0.28, 0.98, 1.66]
	for y: float in levels:
		for z in [-0.44, 0.44]:
			it.box(Vector3(0, y, z), Vector3(3.0, 0.11, 0.06), ORANGE, 0.015)
		it.box(Vector3(0, y + 0.045, 0), Vector3(2.96, 0.03, 0.86), WOOD, 0.0)
		for bay in 2:
			var middle := -0.75 + bay * 1.5
			var top := y + 0.06
			match (stock + bay + levels.find(y)) % 3 if stock == 2 else stock:
				0:
					# Shoe boxes, one pair forgotten outside.
					for i in 4:
						for j in (1 if y > 1.5 and i == 2 else 2):
							carton(it, Vector3(middle - 0.5 + i * 0.335, top + j * 0.17, 0.05), Vector3(0.31, 0.165, 0.62), [ROSE, CREAM, BLUE, CARTON][rng.randi() % 4], rng.randf_range(-0.05, 0.05))
					if y > 1.5:
						product(it, 0, Vector3(middle + 0.17, top + 0.17, 0.1), 0.5, 0.85)
				1:
					for i in 3:
						product(it, 2, Vector3(middle - 0.43 + i * 0.43, top, 0.06 + 0.05 * (i % 2)), rng.randf_range(-0.2, 0.2), 0.72)
				2:
					carton(it, Vector3(middle - 0.32, top, 0), Vector3(0.58, 0.46, 0.66), CARTON, 0.04)
					carton(it, Vector3(middle + 0.33, top, 0.04), Vector3(0.52, 0.34, 0.6), CARTON_DARK, -0.06)
	return it

static func line(load_kind: int) -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.50, 0), Vector3(1.0, 0.16, 3.0), DARK, 0.0)
	it.box(Vector3(0, 0.585, 0), Vector3(0.96, 0.02, 3.0), INK.lightened(0.08), 0.0)
	for s in [-1.0, 1.0]:
		it.box(Vector3(s * 0.55, 0.56, 0), Vector3(0.12, 0.18, 3.0), STEEL, 0.03)
		for i in 6:
			it.drum(Vector3(s * 0.605, 0.56, -1.25 + i * 0.5), 0.035, 0.02, DARK, 8, Basis(Vector3.BACK, -s * PI / 2), 0.0)
		for z in [-1.0, 1.0]:
			it.box(Vector3(s * 0.45, 0.22, z), Vector3(0.10, 0.44, 0.10), STEEL.darkened(0.2), 0.015)
	if load_kind == 0:
		carton(it, Vector3(0.03, 0.595, -0.85), Vector3(0.62, 0.40, 0.58), CARTON, 0.08)
		carton(it, Vector3(-0.04, 0.595, 0.65), Vector3(0.56, 0.32, 0.62), CARTON_DARK, -0.1)
	else:
		carton(it, Vector3(0.05, 0.595, -0.55), Vector3(0.68, 0.24, 0.50), TEAL, -0.12)
		carton(it, Vector3(-0.06, 0.595, 0.95), Vector3(0.52, 0.46, 0.52), CARTON, 0.15)
	return it

static func line_end() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.55, 0), Vector3(1.7, 1.1, 1.5), TEAL, 0.07)
	it.box(Vector3(0, 1.16, -0.1), Vector3(1.3, 0.16, 1.0), CREAM, 0.05)
	it.box(Vector3(0, 0.80, 0.755), Vector3(1.0, 0.52, 0.03), INK, 0.0)
	for i in 6:
		it.box(Vector3(-0.42 + i * 0.168, 0.86, 0.775), Vector3(0.14, 0.40, 0.015), DARK, 0.0)
	it.drum(Vector3(-0.38, 1.24, -0.2), 0.24, 0.22, STEEL, 14)
	it.drum(Vector3(-0.38, 1.46, -0.2), 0.17, 0.03, INK, 14)
	for i in 3:
		it.box(Vector3(0.25 + i * 0.13, 1.25, 0.1), Vector3(0.08, 0.04, 0.30), DARK, 0.0)
	it.box(Vector3(0.55, 1.28, -0.42), Vector3(0.18, 0.12, 0.18), YELLOW, 0.03)
	return it

## Injection moulder for soles that do not match.
static func moulder() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.25, 0), Vector3(3.0, 0.5, 1.15), BLUE, 0.06)
	it.box(Vector3(-0.95, 0.85, 0), Vector3(0.95, 0.75, 1.0), CREAM, 0.07)
	it.box(Vector3(-0.95, 0.90, 0.505), Vector3(0.66, 0.42, 0.02), INK, 0.0)
	it.box(Vector3(-0.95, 1.245, 0), Vector3(0.6, 0.05, 0.6), DARK, 0.015)
	var along := Basis(Vector3.BACK, -PI / 2)
	it.drum(Vector3(-0.5, 0.82, 0), 0.20, 1.35, STEEL, 14, along)
	for i in 4:
		it.drum(Vector3(-0.28 + i * 0.28, 0.82, 0), 0.245, 0.14, ORANGE, 14, along)
	it.box(Vector3(1.15, 0.80, 0), Vector3(0.62, 0.66, 0.82), CREAM, 0.06)
	it.lathe(Vector3(0.42, 1.02, 0), [Vector2(0.09, 0), Vector2(0.10, 0.10), Vector2(0.34, 0.40), Vector2(0.34, 0.50), Vector2(0.29, 0.50), Vector2(0.10, 0.28), Vector2(0, 0.28)], STEEL, 14)
	for i in 3:
		it.box(Vector3(1.02 + i * 0.13, 1.14, 0.18), Vector3(0.075, 0.03, 0.075), [ROSE, YELLOW, TEAL][i], 0.01)
	return it

static func stacker(low: int) -> Forge:
	var it := Forge.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 70 + low
	Goods.pallet(it, 1.5, WOOD)
	for layer in (1 if low else 2):
		for i in 4:
			if layer == 1 and i == 1:
				continue
			carton(it, Vector3((i % 2 - 0.5) * 0.68, 0.12 + layer * 0.52, (i / 2 - 0.5) * 0.68), Vector3(0.655, 0.515, 0.655), CARTON if (i + layer) % 2 else CARTON_DARK, rng.randf_range(-0.03, 0.03))
	if low:
		carton(it, Vector3(-0.28, 0.635, -0.25), Vector3(0.6, 0.36, 0.5), CARTON, 0.35)
	else:
		for x in [-0.34, 0.34]:
			it.box(Vector3(x - 0.17, 0.66, 0.683), Vector3(0.03, 1.02, 0.008), BLUE, 0.0)
	return it

static func drums() -> Forge:
	var it := Forge.new()
	Goods.pallet(it, 1.4, WOOD)
	for i in 4:
		var at := Vector3((i % 2 - 0.5) * 0.66, 0.12, (i / 2 - 0.5) * 0.66)
		var color: Color = [TEAL, BLUE, BLUE, ROSE][i]
		it.lathe(at, [Vector2(0.28, 0), Vector2(0.30, 0.02), Vector2(0.30, 0.26), Vector2(0.318, 0.285), Vector2(0.30, 0.31), Vector2(0.30, 0.54), Vector2(0.318, 0.565), Vector2(0.30, 0.59), Vector2(0.30, 0.83), Vector2(0.28, 0.85), Vector2(0.265, 0.82), Vector2(0, 0.82)], color, 16, Basis.IDENTITY, {10: color.lightened(0.16)})
		it.drum(at + Vector3(0.12, 0.82, 0.1), 0.05, 0.04, CREAM, 8)
		it.box(at + Vector3(0, 0.44, 0.299), Vector3(0.18, 0.15, 0.012), CREAM, 0.0)
	return it

## Rolls of fake leather and lining.
static func rolls() -> Forge:
	var it := Forge.new()
	var across := Basis(Vector3.BACK, -PI / 2)
	var tones := [ROSE, CREAM, TEAL, YELLOW, BLUE, ROSE]
	for s in [-0.75, 0.75]:
		it.box(Vector3(s, 0.05, 0), Vector3(0.12, 0.10, 1.35), WOOD, 0.015)
		for z in [-0.66, 0.66]:
			it.box(Vector3(s, 0.22, z), Vector3(0.10, 0.34, 0.08), WOOD, 0.015)
	var spots := [Vector2(-0.40, 0.29), Vector2(0.0, 0.29), Vector2(0.40, 0.29), Vector2(-0.20, 0.63), Vector2(0.20, 0.63)]
	for i in spots.size():
		var wide := 2.2 - 0.14 * (i % 3)
		it.drum(Vector3(-wide * 0.5, spots[i].y, spots[i].x), 0.195, wide, tones[i], 14, across, 0.02)
		it.drum(Vector3(-wide * 0.5 - 0.06, spots[i].y, spots[i].x), 0.06, wide + 0.12, CARTON_DARK, 8, across, 0.0)
		for x in [-0.55, 0.55]:
			it.drum(Vector3(x - 0.04, spots[i].y, spots[i].x), 0.20, 0.08, CREAM if tones[i] != CREAM else ROSE, 14, across, 0.0)
	return it

static func crate(kind: int) -> Forge:
	var it := Forge.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + kind
	for y in [0.16, 0.40, 0.64]:
		for s in [-1.0, 1.0]:
			it.box(Vector3(0, y, s * 0.56), Vector3(1.5, 0.20, 0.05), WOOD.lightened(rng.randf() * 0.12), 0.012)
			it.box(Vector3(s * 0.73, y, 0), Vector3(0.05, 0.20, 1.1), WOOD.lightened(rng.randf() * 0.12), 0.012)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			it.box(Vector3(x * 0.68, 0.39, z * 0.50), Vector3(0.09, 0.78, 0.09), WOOD.darkened(0.15), 0.012)
	it.box(Vector3(0, 0.34, 0), Vector3(1.42, 0.10, 1.08), INK, 0.0)
	for i in 6:
		var at := Vector3((i % 3 - 1) * 0.44 + rng.randf_range(-0.04, 0.04), 0.38 + rng.randf() * 0.09, (i / 3 - 0.5) * 0.46)
		product(it, kind, at, rng.randf_range(-0.7, 0.7), 0.92)
	return it

static func trolley() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.24, 0), Vector3(1.5, 0.08, 0.85), ORANGE, 0.02)
	for x in [-0.55, 0.55]:
		for z in [-0.33, 0.33]:
			it.drum(Vector3(x, 0.10, z - 0.04), 0.10, 0.08, INK, 10, Basis(Vector3.RIGHT, PI / 2))
	it.pipe([Vector3(-0.72, 0.28, -0.36), Vector3(-0.78, 0.98, -0.36), Vector3(-0.78, 1.02, -0.30), Vector3(-0.78, 1.02, 0.30), Vector3(-0.78, 0.98, 0.36), Vector3(-0.72, 0.28, 0.36)], 0.03, STEEL, 6)
	carton(it, Vector3(-0.28, 0.28, 0), Vector3(0.62, 0.44, 0.62), CARTON, 0.05)
	carton(it, Vector3(0.38, 0.28, 0.02), Vector3(0.52, 0.30, 0.56), CARTON_DARK, -0.1)
	carton(it, Vector3(-0.28, 0.72, 0), Vector3(0.44, 0.28, 0.44), CARTON_DARK, 0.3)
	return it

static func forklift() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.50, 0.25), Vector3(1.05, 0.50, 1.55), YELLOW, 0.09)
	it.box(Vector3(0, 0.78, 0.82), Vector3(1.0, 0.44, 0.50), YELLOW, 0.12)
	it.box(Vector3(0, 0.33, 0.25), Vector3(1.09, 0.16, 1.45), INK, 0.03)
	for x in [-0.52, 0.52]:
		for z: float in [-0.35, 0.78]:
			it.drum(Vector3(x - 0.09, 0.24, z), 0.24, 0.18, INK, 14, Basis(Vector3.BACK, -PI / 2), 0.04)
			it.drum(Vector3(x - 0.10, 0.24, z), 0.11, 0.20, CREAM, 10, Basis(Vector3.BACK, -PI / 2), 0.0)
	it.box(Vector3(0, 0.80, 0.30), Vector3(0.52, 0.14, 0.48), INK, 0.05)
	it.box(Vector3(0, 1.02, 0.53), Vector3(0.50, 0.40, 0.12), INK, 0.05)
	it.pipe([Vector3(0, 0.72, -0.28), Vector3(0, 1.02, -0.12)], 0.03, INK, 6)
	it.drum(Vector3(0, 1.02, -0.12), 0.15, 0.03, INK, 12, Basis(Vector3.RIGHT, 0.5))
	# Cage.
	for x in [-0.46, 0.46]:
		it.pipe([Vector3(x, 0.72, -0.42), Vector3(x, 1.68, -0.22), Vector3(x, 1.72, -0.12), Vector3(x, 1.72, 0.66), Vector3(x, 1.66, 0.74), Vector3(x, 0.95, 0.86)], 0.035, INK, 6)
	for i in 5:
		it.box(Vector3(0, 1.72, -0.10 + i * 0.18), Vector3(0.92, 0.035, 0.05), INK, 0.0)
	# Mast and forks.
	for x in [-0.34, 0.34]:
		it.box(Vector3(x, 0.85, -0.62), Vector3(0.10, 1.55, 0.12), STEEL.darkened(0.25), 0.015)
		it.box(Vector3(x * 0.9, 0.09, -1.25), Vector3(0.13, 0.05, 1.15), STEEL, 0.015)
		it.box(Vector3(x * 0.9, 0.32, -0.72), Vector3(0.13, 0.50, 0.06), STEEL, 0.0)
	for y in [0.45, 1.55]:
		it.box(Vector3(0, y, -0.64), Vector3(0.74, 0.10, 0.08), STEEL.darkened(0.25), 0.015)
	return it

## Quality control: a magnifier, a rubber stamp and a pile that always passes.
static func desk() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.72, 0), Vector3(2.2, 0.08, 1.0), CREAM, 0.025)
	for x in [-0.95, 0.95]:
		it.box(Vector3(x, 0.34, 0), Vector3(0.10, 0.68, 0.85), TEAL, 0.02)
	it.box(Vector3(0.62, 0.50, 0), Vector3(0.56, 0.34, 0.85), TEAL, 0.03)
	it.box(Vector3(0.62, 0.52, 0.43), Vector3(0.20, 0.04, 0.03), CREAM, 0.0)
	it.box(Vector3(0, 0.77, 0.05), Vector3(0.9, 0.015, 0.62), DARK, 0.0)
	product(it, 3, Vector3(-0.02, 0.775, 0.1), 0.15, 0.95)
	it.pipe([Vector3(-0.55, 0.76, -0.3), Vector3(-0.60, 1.18, -0.28), Vector3(-0.22, 1.36, 0.0)], 0.028, STEEL, 6)
	it.pipe([Vector3(-0.02, 1.36, 0.02), Vector3(-0.08, 1.36, 0.15), Vector3(-0.22, 1.36, 0.21), Vector3(-0.36, 1.36, 0.15), Vector3(-0.42, 1.36, 0.02), Vector3(-0.36, 1.36, -0.11), Vector3(-0.22, 1.36, -0.17), Vector3(-0.08, 1.36, -0.11)], 0.03, DARK, 6, true)
	it.drum(Vector3(0.62, 0.76, 0.16), 0.11, 0.05, ROSE, 12)
	it.lathe(Vector3(0.62, 0.81, 0.16), [Vector2(0.04, 0), Vector2(0.035, 0.10), Vector2(0.07, 0.15), Vector2(0.06, 0.21), Vector2(0, 0.22)], WOOD, 10)
	for i in 3:
		it.box(Vector3(-0.78, 0.785 + i * 0.045, 0.12), Vector3(0.34, 0.04, 0.44), [CREAM, ROSE, CREAM][i], 0.0, Basis(Vector3.UP, i * 0.12))
	return it

static func compressor() -> Forge:
	var it := Forge.new()
	var across := Basis(Vector3.BACK, -PI / 2)
	it.lathe(Vector3(-0.85, 0.50, 0), [Vector2(0, 0), Vector2(0.24, 0.04), Vector2(0.34, 0.16), Vector2(0.34, 1.54), Vector2(0.24, 1.66), Vector2(0, 1.70)], ROSE, 16, across)
	for x in [-0.5, 0.5]:
		it.box(Vector3(x, 0.12, 0), Vector3(0.10, 0.24, 0.55), DARK, 0.015)
		it.drum(Vector3(x - 0.035, 0.50, 0), 0.352, 0.07, DARK, 16, across, 0.0)
	it.box(Vector3(-0.28, 0.98, 0), Vector3(0.52, 0.34, 0.42), DARK, 0.05)
	it.drum(Vector3(0.18, 0.82, 0), 0.17, 0.34, STEEL, 12)
	it.pipe([Vector3(0.18, 1.1, 0), Vector3(0.50, 1.12, 0), Vector3(0.56, 1.06, 0), Vector3(0.56, 0.80, 0)], 0.04, STEEL, 6)
	it.drum(Vector3(-0.56, 0.98, 0.0), 0.16, 0.05, CREAM, 12, Basis(Vector3.BACK, PI / 2))
	return it

static func grate() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.01, 0), Vector3(1.8, 0.02, 0.56), DARK, 0.0)
	for i in 16:
		it.box(Vector3(-0.80 + i * 0.1067, 0.024, 0), Vector3(0.045, 0.018, 0.46), STEEL, 0.0)
	return it

static func cone() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.025, 0), Vector3(0.42, 0.05, 0.42), INK, 0.012)
	it.lathe(Vector3(0, 0.05, 0), [Vector2(0.155, 0), Vector2(0.115, 0.18), Vector2(0.085, 0.32), Vector2(0.035, 0.52), Vector2(0, 0.53)], ORANGE, 12, Basis.IDENTITY, {1: CREAM})
	return it

static func bollard() -> Forge:
	var it := Forge.new()
	it.drum(Vector3.ZERO, 0.16, 0.05, DARK, 12)
	it.lathe(Vector3(0, 0.05, 0), [Vector2(0.10, 0), Vector2(0.10, 0.22), Vector2(0.10, 0.42), Vector2(0.10, 0.62), Vector2(0.07, 0.69), Vector2(0, 0.70)], YELLOW, 12, Basis.IDENTITY, {1: INK})
	return it

static func stool() -> Forge:
	var it := Forge.new()
	it.drum(Vector3(0, 0.46, 0), 0.20, 0.07, ROSE, 14)
	it.drum(Vector3(0, 0.05, 0), 0.03, 0.42, STEEL, 8)
	for i in 4:
		var way := Basis(Vector3.UP, i * PI / 2 + 0.3) * Vector3.BACK
		it.pipe([Vector3(0, 0.12, 0), way * 0.22 + Vector3.UP * 0.03], 0.025, STEEL, 5)
	return it

const WALL := 4.0
const WALL_TALL := 4.4
static func wall(kind: int) -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, WALL_TALL * 0.5, -0.15), Vector3(WALL, WALL_TALL, 0.3), Color("a9b0ae"), 0.0)
	it.box(Vector3(0, 0.42, 0.01), Vector3(WALL, 0.84, 0.04), TEAL.darkened(0.12), 0.0)
	it.box(Vector3(0, 0.87, 0.025), Vector3(WALL, 0.07, 0.07), CREAM, 0.0)
	it.box(Vector3(0, 0.07, 0.03), Vector3(WALL, 0.14, 0.07), DARK, 0.0)
	it.box(Vector3(-WALL * 0.5, WALL_TALL * 0.5, 0.04), Vector3(0.28, WALL_TALL, 0.16), STEEL.darkened(0.15), 0.02)
	for y in [0.3, 1.3, 2.3, 3.3]:
		for x in [-0.08, 0.08]:
			it.drum(Vector3(-WALL * 0.5 + x, y, 0.12), 0.025, 0.02, CREAM, 6, Basis(Vector3.RIGHT, PI / 2), 0.0)
	if kind == 1:
		it.box(Vector3(0.1, 1.72, 0.0), Vector3(2.6, 1.3, 0.08), DARK, 0.02)
		for i in 4:
			it.glow = 0.55
			it.box(Vector3(-0.86 + i * 0.64, 1.72, 0.045), Vector3(0.56, 1.12, 0.02), Color("ffdfa6"), 0.0)
			it.glow = 0.0
		it.box(Vector3(0.1, 1.72, 0.06), Vector3(2.5, 0.05, 0.03), DARK, 0.0)
		it.box(Vector3(0.1, 1.02, 0.07), Vector3(2.75, 0.07, 0.20), CREAM, 0.02)
	elif kind == 2:
		var tones := [ORANGE, STEEL, YELLOW]
		for i in 3:
			var x := 0.55 + i * 0.30
			it.pipe([Vector3(-WALL * 0.5, 1.15 + i * 0.22, 0.14), Vector3(x - 0.1, 1.15 + i * 0.22, 0.14), Vector3(x, 1.25 + i * 0.22, 0.14), Vector3(x, WALL_TALL, 0.14)], 0.065, tones[i], 8)
			for bx in [-1.4, -0.4]:
				it.box(Vector3(bx, 1.15 + i * 0.22, 0.09), Vector3(0.06, 0.17, 0.18), DARK, 0.0)
	else:
		it.box(Vector3(0.2, 1.78, 0.04), Vector3(1.25, 0.85, 0.12), STEEL, 0.03)
		for i in 6:
			it.box(Vector3(0.2, 1.47 + i * 0.125, 0.105), Vector3(1.08, 0.06, 0.05), DARK, 0.0, Basis(Vector3.RIGHT, 0.5))
	# Wall lamp.
	it.pipe([Vector3(2.0, 1.50, 0.0), Vector3(2.0, 1.55, 0.26), Vector3(2.0, 1.45, 0.36)], 0.03, DARK, 6)
	it.lathe(Vector3(2.0, 1.20, 0.36), [Vector2(0.22, 0), Vector2(0.20, 0.06), Vector2(0.07, 0.20), Vector2(0, 0.25)], ORANGE, 12)
	it.glow = 1.0
	it.lathe(Vector3(2.0, 1.12, 0.36), [Vector2(0, 0), Vector2(0.10, 0.03), Vector2(0.13, 0.09)], Color("ffe3a0"), 10)
	it.glow = 0.0
	return it

static func roller_door() -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, WALL_TALL * 0.5, -0.22), Vector3(WALL, WALL_TALL, 0.2), Color("8795a3"), 0.0)
	for i in 29:
		it.box(Vector3(0, 0.12 + i * 0.15, -0.10), Vector3(WALL - 0.5, 0.125, 0.07), Color("93a2b1") if i % 2 else Color("a3b1bf"), 0.02)
	it.box(Vector3(0, 0.05, -0.06), Vector3(WALL - 0.45, 0.10, 0.13), INK, 0.015)
	for s in [-1.0, 1.0]:
		it.box(Vector3(s * (WALL * 0.5 - 0.15), WALL_TALL * 0.5, 0.03), Vector3(0.30, WALL_TALL, 0.24), YELLOW, 0.03)
		for i in 10:
			var x: float = s * (WALL * 0.5 - 0.15)
			it.flat([Vector3(x - 0.14, 0.1 + i * 0.4, 0.152), Vector3(x + 0.14, 0.24 + i * 0.4, 0.152), Vector3(x + 0.14, 0.42 + i * 0.4, 0.152), Vector3(x - 0.14, 0.28 + i * 0.4, 0.152)], Vector3.BACK, INK)
	return it

## Advert with the product in relief. The hall adds the invented brand, so it can be translated.
static func poster(kind: int) -> Forge:
	var it := Forge.new()
	it.box(Vector3(0, 0.90, 0.07), Vector3(1.5, 1.25, 0.14), CREAM, 0.02)
	it.box(Vector3(0, 1.03, 0.145), Vector3(1.38, 0.86, 0.01), [TEAL, YELLOW, BLUE, ROSE, ORANGE][kind], 0.0)
	it.box(Vector3(0, 0.44, 0.145), Vector3(1.38, 0.28, 0.01), INK, 0.0)
	var goods: Forge = Goods.product(kind)
	it.append(goods, Transform3D(Basis.from_scale(Vector3(1.12, 1.12, 0.3)), Vector3(0, 1.04, 0.2)))
	return it
