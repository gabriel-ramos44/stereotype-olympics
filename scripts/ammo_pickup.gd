extends Area3D
const RESPAWN_TIME := 8.0
var arena: Node3D
var cooldown := 0.0
var display: Node3D
var elapsed := 0.0
func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var collision := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.85
	shape.height = 1.8
	collision.shape = shape
	collision.position.y = 0.9
	add_child(collision)
	var base := MeshInstance3D.new()
	var pad := CylinderMesh.new()
	pad.top_radius = 0.65
	pad.bottom_radius = 0.65
	pad.height = 0.06
	base.mesh = pad
	base.position.y = 0.04
	base.material_override = arena.material(Color("659eaf"))
	add_child(base)
	display = Node3D.new()
	add_child(display)
	var basket := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.42
	mesh.bottom_radius = 0.32
	mesh.height = 0.35
	basket.mesh = mesh
	basket.material_override = arena.material(Color("e4bb78"))
	display.add_child(basket)
	for x in [-0.18, 0.18]:
		var lump := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.18
		ball.height = 0.3
		lump.mesh = ball
		lump.position = Vector3(x, 0.2, 0)
		lump.material_override = arena.material(Color("754329"))
		display.add_child(lump)
func _physics_process(delta: float) -> void:
	if arena.finished:
		return
	elapsed += delta
	cooldown = maxf(0, cooldown - delta)
	display.visible = cooldown <= 0
	display.position.y = 0.65 + sin(elapsed * 2) * 0.08
	display.rotation.y += delta * 0.6
	if cooldown <= 0:
		for body in get_overlapping_bodies():
			if body.has_method("collect_ammo") and body.collect_ammo(2):
				cooldown = RESPAWN_TIME
				display.hide()
				return
