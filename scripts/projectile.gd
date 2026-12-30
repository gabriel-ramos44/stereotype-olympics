extends CharacterBody3D

signal impacted(point: Vector3, normal: Vector3, target: Object)

var flight_velocity := Vector3.ZERO
var thrower: Node3D
var age := 0.0
var visual: Node3D
const GRAVITY := 18.0
static var shared_shape: SphereShape3D
static var shared_material: StandardMaterial3D

func _ready() -> void:
	collision_layer = 4
	collision_mask = 3
	for actor in thrower.arena.actors:
		if actor.team_id == thrower.team_id:
			add_collision_exception_with(actor)
	var shape := CollisionShape3D.new()
	if shared_shape == null:
		shared_shape = SphereShape3D.new()
		shared_shape.radius = 0.20
		shared_material = StandardMaterial3D.new()
		shared_material.albedo_color = Color("754329")
		shared_material.roughness = 0.92
	shape.shape = shared_shape
	add_child(shape)
	visual = preload("res://scripts/projectile_visual.gd").create(shared_material)
	add_child(visual)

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
			target.receive_projectile(hit.get_position(), thrower)
		impacted.emit(hit.get_position(), hit.get_normal(), target)
		queue_free()
	elif age > 6.0 or position.y < -5.0:
		queue_free()
