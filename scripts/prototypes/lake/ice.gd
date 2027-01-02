extends Node3D
## Island of irregular plates. Vodka melts a plate, and a piece cut off from the largest one sinks whole.
## Plates meet three at a time, so two of them never hold on by a corner alone.
enum {FIRM, WET, LOOSE, HOLE}
const SIDE := 0.82
const THICK := 0.45
const Art = preload("res://scripts/prototypes/lake/ice_art.gd")
const AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, -1)]
static var _paints: Dictionary[Color, StandardMaterial3D] = {}

signal sank(plate: Plate)

var plates: Array[Plate] = []
var cells: Dictionary[Vector2i, Plate] = {}
var melt_time := 1.5
var warn_time := 1.0
## Plates on the announced way of the bear.
var marked: Dictionary[int, bool] = {}
var art := Art.new()
var _doomed := PackedByteArray()
var _stale := true

class Plate:
	var index := 0
	var center := Vector2.ZERO
	var shape := PackedVector2Array()
	var near := PackedInt32Array()
	var state := FIRM
	var left := 0.0
	## Who wetted it or cut it off. The bear is -1.
	var by := -1
	## It sank with a loose piece instead of melting.
	var cut := false

static func to_plane(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

static func to_floor(at: Vector2) -> Vector3:
	return Vector3(at.x, 0, at.y)

static func spot(cell: Vector2) -> Vector2:
	return Vector2(sqrt(3.0) * SIDE * (cell.x + cell.y * 0.5), 1.5 * SIDE * cell.y)

static func paint(color: Color) -> StandardMaterial3D:
	if not _paints.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.5
		_paints[color] = material
	return _paints[color]

## Extents are half the width and half the depth of the island.
func setup(extents: Vector2, random_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = random_seed
	var waves := Vector2(rng.randf() * TAU, rng.randf() * TAU)
	var reach := ceili(maxf(extents.x, extents.y) / SIDE) + 2
	for r in range(-reach, reach + 1):
		for q in range(-reach * 2, reach * 2 + 1):
			var at := spot(Vector2(q, r))
			var even := at * Vector2(extents.y / extents.x, 1)
			var turn := even.angle()
			if even.length() > extents.y - 0.5 + 0.3 * sin(turn * 3.0 + waves.x) + 0.2 * sin(turn * 5.0 + waves.y):
				continue
			var plate := Plate.new()
			plate.index = plates.size()
			for i in 6:
				# The same three cells share this corner, so all of them move it alike.
				var key := Vector2i(q, r) * 3 + AROUND[i] + AROUND[(i + 1) % 6]
				rng.seed = hash([random_seed, key])
				plate.shape.append(spot(Vector2(key) / 3.0) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.05, 0.27))
			for corner in plate.shape:
				plate.center += corner / 6.0
			cells[Vector2i(q, r)] = plate
			plates.append(plate)
	for cell in cells:
		for step in AROUND:
			if cells.has(cell + step):
				cells[cell].near.append(cells[cell + step].index)
	add_child(art)
	art.setup(self)

func plate_at(at: Vector2) -> Plate:
	var r := at.y / (1.5 * SIDE)
	var q := at.x / (sqrt(3.0) * SIDE) - r * 0.5
	var cell := Vector2i(roundi(q), roundi(r))
	for step: Vector2i in [Vector2i.ZERO] + AROUND:
		var plate: Plate = cells.get(cell + step)
		if plate and Geometry2D.is_point_in_polygon(at, plate.shape):
			return plate
	return null

## A foot partly on the ice still holds.
func supports(at: Vector2, slack := 0.14) -> bool:
	for offset: Vector2 in [Vector2.ZERO, Vector2(slack, 0), Vector2(-slack, 0), Vector2(0, slack), Vector2(0, -slack)]:
		var plate := plate_at(at + offset)
		if plate and plate.state != HOLE:
			return true
	return false

func wet(plate: Plate, by: int) -> bool:
	if plate == null or plate.state != FIRM:
		return false
	plate.state = WET
	plate.left = melt_time
	plate.by = by
	_stale = true
	refresh(plate)
	return true

## Plates that a bottle wets when it breaks at a point.
func splash(at: Vector2, amount: int) -> Array[Plate]:
	var result: Array[Plate] = []
	var middle := plate_at(at)
	if middle == null or middle.state == HOLE:
		return result
	var others: Array[Plate] = []
	for i in middle.near:
		if plates[i].state != HOLE:
			others.append(plates[i])
	others.sort_custom(func(a: Plate, b: Plate): return a.center.distance_squared_to(at) < b.center.distance_squared_to(at))
	result.append(middle)
	result.append_array(others.slice(0, amount - 1))
	return result

func mark(list: Array[Plate]) -> void:
	marked.clear()
	for plate in list:
		marked[plate.index] = true
	_stale = true
	for plate in plates:
		refresh(plate)

func tick(delta: float) -> void:
	var melted := -2
	for plate in plates:
		if plate.state != WET and plate.state != LOOSE:
			continue
		plate.left -= delta
		if plate.left <= 0.0:
			plate.cut = plate.state == LOOSE
			plate.state = HOLE
			if not plate.cut:
				melted = plate.by
			_stale = true
			sank.emit(plate)
		refresh(plate)
	if melted > -2:
		split(melted)

## Everything apart from the largest piece comes loose.
func split(by: int) -> void:
	var open := PackedByteArray()
	for plate in plates:
		open.append(int(plate.state == FIRM or plate.state == WET))
	var found := pieces(open)
	var main := largest(found)
	for piece in found:
		if piece == main:
			continue
		for i in piece:
			var plate := plates[i]
			plate.left = minf(plate.left, warn_time) if plate.state == WET else warn_time
			plate.state = LOOSE
			plate.by = by
			refresh(plate)

func pieces(open: PackedByteArray) -> Array[PackedInt32Array]:
	var result: Array[PackedInt32Array] = []
	var left := open.duplicate()
	for start in left.size():
		if not left[start]:
			continue
		left[start] = 0
		var piece := PackedInt32Array([start])
		var i := 0
		while i < piece.size():
			for other in plates[piece[i]].near:
				if left[other]:
					left[other] = 0
					piece.append(other)
			i += 1
		result.append(piece)
	return result

static func largest(found: Array[PackedInt32Array]) -> PackedInt32Array:
	var best := PackedInt32Array()
	for piece in found:
		if piece.size() > best.size():
			best = piece
	return best

## One for each plate that will be gone if nobody pours anything else.
func doomed() -> PackedByteArray:
	if _stale:
		_stale = false
		var open := PackedByteArray()
		for plate in plates:
			open.append(int(plate.state == FIRM and not marked.has(plate.index)))
		_doomed = doomed_without(open)
	return _doomed

func doomed_without(open: PackedByteArray) -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(plates.size())
	result.fill(1)
	for i in largest(pieces(open)):
		result[i] = 0
	return result

func solid_count() -> int:
	var total := 0
	for plate in plates:
		total += int(plate.state != HOLE)
	return total

func refresh(plate: Plate) -> void:
	art.refresh(plate)
