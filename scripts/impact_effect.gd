extends Node3D

var brown := StandardMaterial3D.new()
var drop_mesh := SphereMesh.new()
var stain_mesh := SphereMesh.new()

func _ready() -> void:
	brown.albedo_color = Color("754329")
	brown.roughness = 0.9
	drop_mesh.radius = 1.0
	drop_mesh.height = 2.0
	drop_mesh.radial_segments = 8
	drop_mesh.rings = 4
	stain_mesh.radius = 0.24
	stain_mesh.height = 0.48

func play(point: Vector3, normal := Vector3.UP) -> void:
	var splash := Node3D.new()
	add_child(splash)
	splash.position = point + normal * 0.015
	var stain := MeshInstance3D.new()
	stain.mesh = stain_mesh
	stain.scale = Vector3(1, 0.06, 1)
	stain.quaternion = Quaternion(Vector3.UP, normal.normalized())
	stain.material_override = brown
	splash.add_child(stain)
	for i in range(9):
		var drop := MeshInstance3D.new()
		drop.mesh = drop_mesh
		drop.scale = Vector3.ONE * randf_range(0.035, 0.085)
		drop.material_override = brown
		splash.add_child(drop)
		var direction := Vector3(randf_range(-1, 1), randf_range(0.2, 1), randf_range(-1, 1)).normalized()
		var tween := create_tween().set_parallel(true)
		tween.tween_property(drop, "position", direction * randf_range(0.3, 0.8), 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(drop, "scale", Vector3.ZERO, 0.45)
	var cleanup := create_tween()
	cleanup.tween_interval(0.5)
	cleanup.tween_callback(splash.queue_free)
