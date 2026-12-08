extends CharacterBody3D

var flight_velocity := Vector3.ZERO
var thrower: Node3D
var age := 0.0
var visual: Node3D
const GRAVITY := 18.0

func _ready() -> void:
	collision_layer = 4
	collision_mask = 3
	add_collision_exception_with(thrower)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.20
	shape.shape = sphere
	add_child(shape)
	visual = Node3D.new()
	add_child(visual)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("754329")
	material.roughness = 0.92
	# Stacked, tapered coils and a curled tip: a small cartoon silhouette.
	for i in range(4):
		var coil := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.20 - i * 0.043
		mesh.height = mesh.radius * 2.0
		mesh.radial_segments = 12
		mesh.rings = 6
		coil.mesh = mesh
		coil.scale = Vector3(1, 0.52, 0.85)
		coil.position = Vector3(0.018 * i * i, -0.10 + i * 0.095, 0)
		coil.material_override = material
		visual.add_child(coil)

func _physics_process(delta: float) -> void:
	age += delta
	visual.rotate_y(delta * 4.0)
	# Swept constant-acceleration integration prevents tunneling.
	var motion := flight_velocity * delta + Vector3.DOWN * GRAVITY * delta * delta * 0.5
	flight_velocity.y -= GRAVITY * delta
	var hit := move_and_collide(motion)
	if hit:
		var target := hit.get_collider()
		if target.has_method("receive_projectile"):
			target.receive_projectile(hit.get_position())
		get_parent().impact(hit.get_position(), hit.get_normal())
		queue_free()
	elif age > 6.0 or position.y < -5.0:
		queue_free()


