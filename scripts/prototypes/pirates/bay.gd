extends RefCounted
## Shape of the bay for the rules: a round shore and round rocks on the plane y = 0.
## Every ring repeats once per player, so nobody starts closer to anything.
const RADII := {2: 46.0, 3: 51.0, 4: 56.0, 5: 61.0, 6: 66.0}
const START := 0.72
var count := 6
var radius := 66.0
## Centre on the sea, radius and height.
var rocks: Array[Dictionary] = []

func _init(players := 6) -> void:
	count = clampi(players, 2, 6)
	radius = RADII[count]
	# Few players get two large rocks each, so there is always cover between them.
	var large := 2 if count < 4 else 1
	ring(count * large, radius * 0.47, 0.5 if large == 2 else 0.38, 5.0, 7.5)
	ring(count, radius * 0.47 if large == 2 else 15.5, 0.5 if large == 2 else 0.68, 2.0, 4.6)
	ring(count, radius * 0.83, 0.56, 3.2, 5.4)

## Turn is the place between two starts, from 0 to 1.
func ring(amount: int, distance: float, turn: float, size: float, height: float) -> void:
	for i in amount:
		var angle := TAU * (i + turn) / amount
		rocks.append({"at": Vector3(cos(angle), 0, sin(angle)) * distance, "radius": size, "height": height})

func spawn(slot: int) -> Vector3:
	var angle := TAU * slot / count
	return Vector3(cos(angle), 0, sin(angle)) * radius * START

func is_clear(at: Vector3, margin: float) -> bool:
	return Vector2(at.x, at.z).length() < radius - margin and rocks.all(func(rock: Dictionary): return rock.at.distance_to(at) > rock.radius + margin)

## How far along the segment the first rock is, from 0 to 1. INF when the way is free.
func rock_hit(from: Vector3, to: Vector3) -> float:
	var first := INF
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	for rock in rocks:
		var part := Geometry2D.segment_intersects_circle(a, b, Vector2(rock.at.x, rock.at.z), rock.radius)
		if part >= 0.0 and part < first and lerpf(from.y, to.y, part) < rock.height:
			first = part
	return first

## Same waves as waves.gdshaderinc, lower by the shore. They only move what is seen.
func height(at: Vector3, clock: float) -> float:
	var calm := lerpf(1.0, 0.3, smoothstep(radius - 16.0, radius, Vector2(at.x, at.z).length()))
	return calm * (0.28 * sin(at.x * 0.21 + at.z * 0.09 + clock * 1.1) + 0.18 * sin(at.z * 0.31 - at.x * 0.12 + clock * 1.5))
