extends Area3D
const RESPAWN_TIME := 8.0
var arena: Node3D
var cooldown := 0.0
var dynamic_spawn := false
var selected := true
var display: Node3D
var elapsed := 0.0
var pickup_material: StandardMaterial3D
var was_available := true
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
	pickup_material = StandardMaterial3D.new()
	pickup_material.albedo_color = Color("754329")
	pickup_material.roughness = 0.9
	display = preload("res://scripts/projectile_visual.gd").create(pickup_material)
	display.scale = Vector3.ONE * 2.5
	add_child(display)

func update_availability() -> void:
	var available := cooldown <= 0
	pickup_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED if available else BaseMaterial3D.TRANSPARENCY_ALPHA
	pickup_material.albedo_color.a = 1.0 if available else 0.22
	for mesh in display.get_children():
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if available else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	was_available = available
func _physics_process(delta: float) -> void:
	if arena.finished or arena.countdown_left > 0:
		return
	elapsed += delta
	cooldown = maxf(0, cooldown - delta)
	if dynamic_spawn and (not selected or (cooldown <= 0 and not was_available)):
		return
	if was_available != (cooldown <= 0):
		update_availability()
	display.position.y = 0.65 + sin(elapsed * 2) * 0.08
	display.rotation.y += delta * 0.6
	if cooldown <= 0:
		for body in get_overlapping_bodies():
			if body.has_method("collect_ammo") and body.collect_ammo(2):
				cooldown = RESPAWN_TIME
				update_availability()
				if dynamic_spawn:
					selected = false
					display.hide()
				return
