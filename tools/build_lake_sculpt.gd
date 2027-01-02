extends RefCounted
## Soft bodies made of round lumps that melt into each other. Gives one smooth skin, painted and weighted by the lumps.
## Each lump is a cone between two balls: from, to, radius at each end, colour and the bone that moves it.
var lumps: Array[Dictionary] = []
## How far two lumps blend.
var blend := 0.12
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var index := PackedInt32Array()

func lump(from: Vector3, to: Vector3, start: float, end: float, color: Color, bone: int) -> void:
	lumps.append({"from": from, "to": to, "start": start, "end": end, "color": color, "bone": bone})

static func away(item: Dictionary, at: Vector3) -> float:
	var along: Vector3 = item.to - item.from
	var part := clampf((at - item.from).dot(along) / maxf(0.000001, along.length_squared()), 0.0, 1.0)
	return at.distance_to(item.from + along * part) - lerpf(item.start, item.end, part)

func distance(at: Vector3) -> float:
	var total := 0.0
	for item in lumps:
		total += exp(-away(item, at) / blend * 4.0)
	return -log(maxf(total, 1e-30)) * blend / 4.0

func slope(at: Vector3) -> Vector3:
	var step := 0.012
	return Vector3(distance(at + Vector3(step, 0, 0)) - distance(at - Vector3(step, 0, 0)), distance(at + Vector3(0, step, 0)) - distance(at - Vector3(0, step, 0)), distance(at + Vector3(0, 0, step)) - distance(at - Vector3(0, 0, step))) / (2.0 * step)

## One point in each cell that the surface crosses, joined by squares.
func skin(box: AABB, cell: float) -> void:
	var size := Vector3i((box.size / cell).ceil()) + Vector3i.ONE
	var field := PackedFloat32Array()
	field.resize(size.x * size.y * size.z)
	for z in size.z:
		for y in size.y:
			for x in size.x:
				field[x + size.x * (y + size.y * z)] = distance(box.position + Vector3(x, y, z) * cell)
	var steps := [1, size.x, size.x * size.y]
	var found := {}
	for z in size.z - 1:
		for y in size.y - 1:
			for x in size.x - 1:
				var base: int = x + size.x * (y + size.y * z)
				var inside := 0
				for corner in 8:
					inside += int(field[base + (corner & 1) * steps[0] + (corner >> 1 & 1) * steps[1] + (corner >> 2) * steps[2]] < 0.0)
				if inside == 0 or inside == 8:
					continue
				var at := box.position + (Vector3(x, y, z) + Vector3.ONE * 0.5) * cell
				for i in 4:
					var way := slope(at)
					at -= way * distance(at) / maxf(0.2, way.length_squared())
				found[base] = points.size()
				add_point(at)
	for z in range(1, size.z - 1):
		for y in range(1, size.y - 1):
			for x in range(1, size.x - 1):
				var base: int = x + size.x * (y + size.y * z)
				for axis in 3:
					var first := field[base] < 0.0
					if first == (field[base + steps[axis]] < 0.0):
						continue
					var u: int = steps[(axis + 1) % 3]
					var v: int = steps[(axis + 2) % 3]
					var square := [found[base], found[base - u], found[base - u - v], found[base - v]]
					if not first:
						index.append_array([square[0], square[1], square[2], square[0], square[2], square[3]])
					else:
						index.append_array([square[0], square[2], square[1], square[0], square[3], square[2]])

func add_point(at: Vector3) -> void:
	points.append(at)
	normals.append(slope(at).normalized())
	var tint := Color(0, 0, 0, 0)
	var total := 0.0
	var pull := {}
	for item in lumps:
		var near := away(item, at)
		var share := exp(-near / 0.022)
		tint += item.color * share
		total += share
		pull[item.bone] = pull.get(item.bone, 0.0) + exp(-near / 0.05)
	tint /= total
	colors.append(Color(tint.r, tint.g, tint.b, 1.0))
	var order := pull.keys()
	order.sort_custom(func(a, b): return pull[a] > pull[b])
	var sum := 0.0
	for i in mini(4, order.size()):
		sum += pull[order[i]]
	for i in 4:
		bones.append(order[i] if i < order.size() else 0)
		weights.append(pull[order[i]] / sum if i < order.size() else 0.0)
