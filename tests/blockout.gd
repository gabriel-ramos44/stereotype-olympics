extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	arena.countdown_seconds = 0
	root.add_child(arena)
	await create_timer(0.3).timeout
	arena.player.set_physics_process(false)
	arena.opponent.set_physics_process(false)
	arena.set_physics_process(false)
	var world = arena.environment_builder
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	for index in range(6):
		query.transform.origin = world.get_spawn(index) + Vector3.UP * 0.9
		assert(arena.get_world_3d().direct_space_state.intersect_shape(query).is_empty(), "Spawn must be clear")
	# Check walking connectivity with a standing capsule, not just visual gaps.
	var walkable := {}
	for x in range(-18, 18):
		for z in range(-15, 15):
			query.transform.origin = Vector3(x + 0.5, 0.95, z + 0.5)
			if arena.get_world_3d().direct_space_state.intersect_shape(query).is_empty():
				walkable[Vector2i(x, z)] = true
	var start := Vector2i(-15, 0)
	var visited := {start: true}
	var queue := [start]
	var cursor := 0
	while cursor < queue.size():
		var cell: Vector2i = queue[cursor]
		cursor += 1
		for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var neighbor: Vector2i = cell + direction
			if walkable.has(neighbor) and not visited.has(neighbor):
				visited[neighbor] = true
				queue.append(neighbor)
	for at in world.get_ammo_positions():
		assert(visited.has(Vector2i(floori(at.x), floori(at.z))), "Supplies must be reachable")
	for index in range(6):
		var spawn: Vector3 = world.get_spawn(index)
		assert(visited.has(Vector2i(floori(spawn.x), floori(spawn.z))), "Every spawn must connect to all routes")
		for other in range(index):
			var rival: Vector3 = world.get_spawn(other)
			assert(spawn.distance_to(rival) > 12.0, "Starts must be apart")
			if spawn.distance_to(rival) < 17.0:
				for side in [-0.3, 0.0, 0.3]:
					var offset: Vector3 = Vector3.UP + (rival - spawn).normalized().rotated(Vector3.UP, PI * 0.5) * side
					var line := PhysicsRayQueryParameters3D.create(spawn + offset, rival + offset, 1)
					assert(not arena.get_world_3d().direct_space_state.intersect_ray(line).is_empty(), "Close starts must not see each other")
	for at in [Vector3(-6, 1, 0), Vector3(6, 1, 0), Vector3(0, 1, -5), Vector3(0, 1, 5)]:
		query.transform.origin = at
		assert(arena.get_world_3d().direct_space_state.intersect_shape(query).is_empty(), "Core entrance must fit a standing actor")
	var sight := PhysicsRayQueryParameters3D.create(Vector3(-15, 1.5, 0), Vector3(15, 1.5, 0), 1)
	assert(not arena.get_world_3d().direct_space_state.intersect_ray(sight).is_empty(), "Spawn sightline must be blocked")
	arena.hud.hide()
	var gameplay: Transform3D = arena.camera.global_transform
	arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	arena.camera.size = 34
	arena.camera.position = Vector3(0, 40, 0)
	arena.camera.look_at(Vector3.ZERO, Vector3.FORWARD)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/blockout-overview.png")
	arena.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	arena.camera.global_transform = gameplay
	arena.hud.show()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/blockout-start.png")
	print("PASS: six clear starts, four core entrances, connected routes/supplies, blocked spawn sightline")
	arena.queue_free()
	await create_timer(0.2).timeout
	print("TEST_RESULT: PASS")
	quit(0)
