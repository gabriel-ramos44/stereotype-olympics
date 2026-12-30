extends RefCounted
## Isolated ground fixture for movement/pose regressions, not a playable scene.
static func create() -> Node3D:
	var match_node := preload("res://scripts/minigames/kangaroo/kangaroo_match.gd").new()
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(300, 1, 300)
	collision.shape = shape
	floor_body.position.y = -0.5
	floor_body.add_child(collision)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = shape.size
	visual.mesh = mesh
	floor_body.add_child(visual)
	match_node.add_child(floor_body)
	return match_node
