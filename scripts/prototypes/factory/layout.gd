extends Node3D
## Round floor with the loading platform in the middle. Stations are spread evenly for two to six players,
## so everyone has the same distances. Fewer players get a smaller floor and meet more often.
const Kit = preload("res://scripts/prototypes/factory/kit.gd")
const RADII := {2: 7.0, 3: 7.0, 4: 7.5, 5: 8.0, 6: 8.5}
const WIDTH := 4.5
const DEPTH := 4.0
const PLATFORM := 1.6
const TILT := deg_to_rad(50.0)
var count := 0
var radius := 0.0

static func turn(slot: int, players: int) -> float:
	return TAU * slot / players

## Local +Z points outwards, so each owner sees the own station the same way.
static func station(slot: int, players: int, distance: float) -> Transform3D:
	var basis := Basis(Vector3.UP, turn(slot, players))
	return Transform3D(basis, basis.z * distance)

## The rail between stations. Nobody leaves the floor.
static func rail_at(distance: float) -> float:
	return distance - 1.65

## Height of the picture that fits the whole floor.
static func view_size(distance: float) -> float:
	return 2.0 * (distance + DEPTH * 0.5) * sin(TILT) + 2.2

## Start and end of each straight piece of rail.
static func rail_pieces(players: int, distance: float) -> Array[PackedVector3Array]:
	var result: Array[PackedVector3Array] = []
	var corner := atan2(WIDTH * 0.5, distance - DEPTH * 0.5)
	for slot in players:
		var from := turn(slot, players) + corner
		var to := turn(slot + 1, players) - corner
		var pieces := maxi(1, ceili((to - from) / deg_to_rad(15.0)))
		for i in pieces:
			var a := lerpf(from, to, float(i) / pieces)
			var b := lerpf(from, to, float(i + 1) / pieces)
			result.append(PackedVector3Array([Vector3(sin(a), 0, cos(a)) * rail_at(distance), Vector3(sin(b), 0, cos(b)) * rail_at(distance)]))
	return result

func setup(players: int, distance: float, yaw: float) -> void:
	count = players
	radius = distance
	var body := StaticBody3D.new()
	add_child(body)
	Kit.wall(body, Vector3(90, 1, 90), Vector3(0, -0.5, 0))
	var drum := CollisionShape3D.new()
	drum.shape = CylinderShape3D.new()
	drum.shape.radius = PLATFORM
	drum.shape.height = 3.0
	drum.position.y = 1.5
	body.add_child(drum)
	for piece in rail_pieces(count, radius):
		var along := Basis.looking_at(piece[1] - piece[0])
		var shape := Kit.wall(body, Vector3(0.16, 3.0, piece[0].distance_to(piece[1]) + 0.1), (piece[0] + piece[1]) * 0.5 + Vector3.UP * 1.5)
		shape.basis = along
	var hall := preload("res://scripts/prototypes/factory/hall.gd").new()
	add_child(hall)
	hall.setup(count, radius, yaw)
