extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for tick in count:
		await physics_frame

func run() -> void:
	# A second map is built exclusively from map data and shared components.
	var map := preload("res://scripts/minigames/kangaroo/maps/kangaroo_map.gd").new()
	map.position = Vector3(20, 3, 10)
	map.rotation.y = PI * .5
	map.spawn_marker = NodePath("Entry")
	map.fall_height = -3
	var entry := Marker3D.new()
	entry.name = "Entry"
	entry.position = Vector3(0, .02, 0)
	map.add_child(entry)
	entry.owner = map
	var floor_body := StaticBody3D.new()
	map.add_child(floor_body)
	floor_body.owner = map
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12, 1, 12)
	collider.shape = box
	collider.position.y = -.5
	floor_body.add_child(collider)
	collider.owner = map
	var checkpoint := preload("res://scripts/minigames/kangaroo/maps/kangaroo_checkpoint.gd").new()
	checkpoint.position = Vector3(10, 0, 0)
	checkpoint.respawn_offset = Vector3(0, .02, 0)
	checkpoint.respawn_yaw = -.25
	map.add_child(checkpoint)
	checkpoint.owner = map
	var checkpoint_shape := collider.duplicate()
	checkpoint.add_child(checkpoint_shape)
	checkpoint_shape.owner = map
	var packed := PackedScene.new()
	assert(packed.pack(map) == OK)
	map.free()
	var arena = preload("res://scenes/minigames/kangaroo/kangaroo_match.tscn").instantiate()
	arena.map_scene = packed
	arena.capture_mouse = false
	arena.show_riders = false
	arena.team_size = 3
	root.add_child(arena)
	await frames(10)
	assert(arena.actors.size() == 6)
	for actor in arena.actors:
		assert(actor.is_on_floor())
	assert(arena.player.global_position.distance_to(arena.to_global(arena.participant_start(0))) < .1)
	assert(is_equal_approx(arena.yaw, PI * .5))
	var surface = arena.get_node("Course").get_child(2)
	var recovery: Vector3 = surface.to_global(surface.respawn_offset)
	arena.player.reset_at(recovery + Vector3.UP)
	await frames(60)
	assert(arena.checkpoints.has(arena.player))
	assert(not arena.checkpoints.has(arena.actors[1]))
	arena.player.reset_at(Vector3(20, -1, 10))
	await frames(20)
	assert(arena.player.global_position.distance_to(recovery) < .1)
	assert(is_equal_approx(arena.yaw, PI * .5 - .25))
	arena.reset()
	await frames(10)
	assert(arena.checkpoints.is_empty())
	assert(arena.player.global_position.distance_to(arena.to_global(arena.participant_start(0))) < .1)
	arena.queue_free()
	await frames(2)
	print("TEST_RESULT: PASS")
	quit()
