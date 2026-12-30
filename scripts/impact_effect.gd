extends Node3D

var brown := StandardMaterial3D.new()
var accent := StandardMaterial3D.new()
var drop_mesh := SphereMesh.new()
var stains := preload("res://scripts/scenery_splatters.gd").new()

func _ready() -> void:
	accent.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	accent.albedo_color = Color("ffe098")
	brown.albedo_color = Color("754329")
	brown.roughness = 0.9
	drop_mesh.radius = 1.0
	drop_mesh.height = 2.0
	drop_mesh.radial_segments = 8
	drop_mesh.rings = 4
	add_child(stains)

func play(point: Vector3, normal: Vector3, target: Object) -> void:
	if target is StaticBody3D:
		stains.place(point, normal, target)
	var splash := Node3D.new()
	add_child(splash)
	splash.position = point + normal * 0.015
	if target is CharacterBody3D:
		# Short radial accents in the camera plane, depth-tested against cover.
		var basis := get_viewport().get_camera_3d().global_basis
		for i in 5:
			var ray := MeshInstance3D.new()
			ray.mesh = drop_mesh
			ray.material_override = accent
			splash.add_child(ray)
			ray.basis = basis * Basis(Vector3.BACK, TAU*i/5.0+.32)
			var direction := ray.basis.y
			ray.position = direction*.10
			ray.scale = Vector3(.021,.081,.021)
			var burst := create_tween().set_parallel(true)
			burst.tween_property(ray,"position",direction*.39,.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			burst.tween_property(ray,"scale",Vector3.ZERO,.18)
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
