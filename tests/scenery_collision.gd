extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	arena.countdown_seconds = 0
	root.add_child(arena)
	await create_timer(0.1).timeout
	arena.set_physics_process(false)
	for actor in arena.actors:
		actor.set_physics_process(false)
	arena.get_node("AmmoDirector").set_physics_process(false)
	await physics_frame
	await physics_frame
	var world = arena.environment_builder
	var art = world.get_node("CourtyardArt")
	assert(not world.has_node("WestBoundary"), "Remove the old invisible perimeter")
	var pole: StaticBody3D
	for body in art.find_children("PropCollision", "StaticBody3D", true, false):
		var shape: CollisionShape3D = body.get_child(0)
		var center := shape.global_position
		center.y = minf(center.y, 1.0)
		var ray := PhysicsRayQueryParameters3D.create(center - Vector3(0, 0, signf(center.z)) * 1.4, center, 1)
		var hit = arena.get_world_3d().direct_space_state.intersect_ray(ray)
		assert(not hit.is_empty() and hit.collider == body, "Accessible prop must block world queries: " + str(body.get_parent().name))
		if str(body.get_parent().name).begins_with("wire pole"):
			pole = body
	assert(pole != null)
	var pole_center: Vector3 = pole.get_child(0).global_position
	arena.player.position = Vector3(pole_center.x - 1.3, 0.05, pole_center.z)
	var contact = arena.player.move_and_collide(Vector3.RIGHT * 2.6)
	assert(contact != null and contact.get_collider() == pole, "Character must stop against the pole trunk")
	arena.player.position = Vector3(-13.5, 0.05, 0)
	arena.spawn_projectile(Vector3(pole_center.x - 1.3, 1.3, pole_center.z), Vector3(10, 0, 0), arena.player)
	var projectile = arena.get_children().filter(func(node): return node is CharacterBody3D and node.has_signal("impacted"))[0]
	var impacts: Array = []
	projectile.impacted.connect(func(point, _normal, _target): impacts.append(point))
	await create_timer(0.3).timeout
	assert(not is_instance_valid(projectile) and impacts.size() == 1, "Actual projectile must impact the pole")
	arena.player.position = Vector3(-17.5, 0.05, 0)
	contact = arena.player.move_and_collide(Vector3.LEFT * 3)
	assert(contact != null and contact.get_collider().name == "ArchitectureCollision", "Visible building must stop the player")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			arena.player.position = Vector3(sx * 16, 0.05, sz * 13)
			contact = arena.player.move_and_collide(Vector3(sx * 5, 0, sz * 5))
			assert(contact != null and str(contact.get_collider().get_parent().name).begins_with("FacadeCorner"), "Every diagonal exit must be closed by visible corner architecture")
	print("PASS: all four corner buildings block diagonal character movement")
	print("PASS: prop collision queries, character blocked by pole and building, actual projectile impacts pole, no old invisible perimeter")
	var space = arena.get_world_3d().direct_space_state
	for side in [-1.0, 1.0]:
		for x in [-12.5, -7.5, -2.5, 2.5, 7.5, 12.5]:
			for y in [1.2, 2.5]:
				var ray := PhysicsRayQueryParameters3D.create(Vector3(x,y,side*14), Vector3(x,y,side*19),1)
				assert(not space.intersect_ray(ray).is_empty(), "North/south module seam must be closed")
		for z in [-9.0, -3.0, 3.0, 9.0]:
			var ray := PhysicsRayQueryParameters3D.create(Vector3(side*17,1.2,z), Vector3(side*22,1.2,z),1)
			assert(not space.intersect_ray(ray).is_empty(), "East/west module seam must be closed")
		for x in [-10.0, 0.0, 10.0]:
			var ray := PhysicsRayQueryParameters3D.create(Vector3(x,14,side*23), Vector3(x,0,side*23),1)
			var hit = space.intersect_ray(ray)
			assert(not hit.is_empty() and str(hit.collider.get_parent().name).begins_with("Facade"), "Visible roofs must extend behind the facade rows")
	print("PASS: facade seams closed on four sides and rear building volumes cover elevated views")
	arena.block(Vector3(0, 30, 0), Vector3(4, 2, 4), Color.WHITE)
	await physics_frame
	await physics_frame
	var top = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 32, 0), Vector3(0, 30, 0), 1))
	var stains = arena.effects.stains
	assert(stains.place(Vector3(2, 30, 0), Vector3.RIGHT, top.collider))
	assert(not stains.place(Vector3(1.999, 31, 0), Vector3.UP, top.collider))
	var before := mark_count(stains)
	arena.spawn_projectile(Vector3(0, 32, 0), Vector3.DOWN * 6, arena.player)
	await create_timer(0.9).timeout
	assert(mark_count(stains) == before + 1, "Floor splatter survives droplet cleanup")
	arena.impact(arena.player.position, Vector3.UP, arena.player)
	assert(mark_count(stains) == before + 1, "Actors do not leave floating marks")
	for i in 600:
		assert(stains.place(top.position, top.normal, top.collider))
	assert(mark_count(stains) == before + 601)
	assert(stains.get_child_count() <= 8)
	print("PASS: persistent floor and wall splatters, edge rejection and 600 batched marks")
	arena.queue_free()
	await create_timer(0.2).timeout
	print("TEST_RESULT: PASS")
	quit(0)

func mark_count(stains: Node) -> int:
	var total := 0
	for renderer in stains.get_children():
		total += renderer.multimesh.visible_instance_count
	return total
