extends Node3D
## Decorative bodies own their collision, contact impulse and round reset.
var bodies: Array[RigidBody3D] = []
var homes: Array[Transform3D] = []

func install(visual: Node3D, movable: bool, mass_value := 2.0) -> void:
	var bounds: AABB = preload("res://scripts/minigames/street/street_dressing.gd").measure(visual, Transform3D.IDENTITY)
	var body: PhysicsBody3D = RigidBody3D.new() if movable else StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 3
	add_child(body)
	body.global_position = visual.get_parent().to_global(bounds.get_center())
	visual.reparent(body, true)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = bounds.size.max(Vector3.ONE * 0.03)
	collider.shape = shape
	body.add_child(collider)
	if body is RigidBody3D:
		body.mass = mass_value
		body.contact_monitor = true
		body.max_contacts_reported = 4
		body.body_entered.connect(func(other: Node):
			if other is CharacterBody3D:
				var velocity: Vector3 = other.velocity
				body.apply_central_impulse((velocity.limit_length(7.0) + Vector3.UP * minf(velocity.length() * 0.45, 2.0)) * body.mass)
		)
		bodies.append(body)
		homes.append(body.global_transform)

func reset() -> void:
	for i in bodies.size():
		bodies[i].global_transform = homes[i]
		bodies[i].linear_velocity = Vector3.ZERO
		bodies[i].angular_velocity = Vector3.ZERO
		bodies[i].sleeping = false
