extends Node3D

# One source for layout dimensions, spawns and supplies; units are metres.
const PLAY_AREA := Rect2(-18, -15, 36, 30)
var materials: Dictionary = {}

func material(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var surface := StandardMaterial3D.new()
		surface.albedo_color = color
		surface.roughness = 0.95
		materials[color] = surface
	return materials[color]

func block(at: Vector3, size: Vector3, color: Color, solid := true) -> void:
	var piece: Node3D = StaticBody3D.new() if solid else Node3D.new()
	piece.name = "Block_%02d" % get_child_count()
	piece.position = at
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material(color)
	piece.add_child(mesh)
	if solid:
		var collision := CollisionShape3D.new()
		collision.name = "Collision"
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		piece.add_child(collision)
	add_child(piece)

func constrain_position(point: Vector3, margin := 0.45) -> Vector3:
	return Vector3(clampf(point.x, PLAY_AREA.position.x + margin, PLAY_AREA.end.x - margin), point.y, clampf(point.z, PLAY_AREA.position.y + margin, PLAY_AREA.end.y - margin))

func get_spawn(team: int, index: int) -> Vector3:
	var group := "TeamAStarts" if team == 0 else "TeamBStarts"
	return get_node(group).get_child(index).position

func get_ammo_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for marker in $SupplyStarts.get_children():
		positions.append(marker.position)
	return positions
