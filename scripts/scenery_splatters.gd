extends Node3D

const BATCH_SIZE := 128
var meshes: Array[Mesh] = []
var batches: Dictionary[int, MultiMesh] = {}
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("65402b")
	material.roughness = 0.92
	rng.seed = 317
	for variant in 4:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(material)
		add_blob(surface, Vector3.ZERO, 0.60, 28)
		for i in 4:
			var angle := i * TAU / 4 + rng.randf_range(-0.45, 0.45)
			add_blob(surface, Vector3(cos(angle), 0, sin(angle)) * 0.83, rng.randf_range(0.055, 0.12), 7)
		meshes.append(surface.commit())
	rng.randomize()

func add_blob(surface: SurfaceTool, center: Vector3, radius: float, sides: int) -> void:
	var rim := PackedVector3Array()
	for i in sides:
		var angle := TAU * i / sides
		var reach := radius * rng.randf_range(0.65, 1.35)
		rim.append(center + Vector3(cos(angle), 0, sin(angle)) * reach)
	for i in sides:
		for vertex: Vector3 in [center, rim[i], rim[(i + 1) % sides]]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(vertex)

func place(point: Vector3, normal: Vector3, body: StaticBody3D) -> bool:
	if normal.is_zero_approx():
		return false
	var basis := Basis(Quaternion(Vector3.UP, normal.normalized())).rotated(normal.normalized(), rng.randf_range(0, TAU))
	var radius := rng.randf_range(0.20, 0.34)
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = body.collision_layer
	var space := get_world_3d().direct_space_state
	# Fit the footprint to the same flat surface, including near a ledge.
	for attempt in 2:
		var fits := true
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
			var sample := point + (basis.x * corner.x + basis.z * corner.y) * radius
			query.from = sample + normal * 0.045
			query.to = sample - normal * 0.045
			var hit := space.intersect_ray(query)
			if hit.is_empty() or hit.collider != body or normal.dot(hit.normal) < 0.98 or absf(normal.dot(hit.position - sample)) > 0.003:
				fits = false
				break
		if fits:
			var placement := Transform3D(basis.scaled(Vector3.ONE * radius), point + normal * rng.randf_range(0.005, 0.009))
			append_mark(global_transform.affine_inverse() * placement)
			return true
		radius *= 0.45
	return false

func append_mark(placement: Transform3D) -> void:
	var variant := rng.randi_range(0, meshes.size() - 1)
	var batch: MultiMesh = batches.get(variant)
	if batch == null or batch.visible_instance_count == BATCH_SIZE:
		batch = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = meshes[variant]
		batch.instance_count = BATCH_SIZE
		batch.visible_instance_count = 0
		var renderer := MultiMeshInstance3D.new()
		renderer.multimesh = batch
		renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(renderer)
		batches[variant] = batch
	batch.set_instance_transform(batch.visible_instance_count, placement)
	batch.visible_instance_count += 1
