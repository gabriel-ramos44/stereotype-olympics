extends Node3D

# One source for layout dimensions, spawns and supplies; units are metres.
const PLAY_AREA := Rect2(-18, -15, 36, 30)
var materials: Dictionary = {}
var sole_mesh: QuadMesh
var previous_msaa: Viewport.MSAA

func _enter_tree() -> void:
	previous_msaa = get_viewport().msaa_3d
	if previous_msaa == Viewport.MSAA_DISABLED:
		get_viewport().msaa_3d = Viewport.MSAA_2X

func _exit_tree() -> void:
	if previous_msaa == Viewport.MSAA_DISABLED:
		get_viewport().msaa_3d = previous_msaa

func light_actor(skeleton: Skeleton3D, body: ShaderMaterial) -> void:
	body.set_shader_parameter("ground_bounce", Vector3(.44,.225,.12))
	if not sole_mesh:
		sole_mesh = QuadMesh.new()
		var shader_material := ShaderMaterial.new()
		shader_material.shader = preload("res://assets/environment/india_sole.gdshader")
		sole_mesh.material = shader_material
	for bone in [&"LeftFoot", &"RightFoot"]:
		var anchor := BoneAttachment3D.new()
		skeleton.add_child(anchor)
		anchor.bone_name = bone
		var contact := MeshInstance3D.new()
		contact.mesh = sole_mesh
		contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		contact.extra_cull_margin = .4
		anchor.add_child(contact)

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

func get_spawn(index: int) -> Vector3:
	return $Starts.get_child(index).position

# Everybody starts looking at the middle of the courtyard.
func get_spawn_yaw(index: int) -> float:
	var at := get_spawn(index)
	return atan2(at.x, at.z)

func get_ammo_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for marker in $SupplyStarts.get_children():
		positions.append(marker.position)
	return positions
