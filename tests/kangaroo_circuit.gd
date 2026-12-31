extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for tick in count:
		await physics_frame

func run() -> void:
	var arena = load("res://scenes/kangaroo_circuit.tscn").instantiate()
	arena.capture_mouse = false
	arena.countdown_seconds = 0
	arena.show_riders = false
	arena.team_size = 3
	root.add_child(arena)
	await frames(8)
	assert(arena.actors.size() == 6)
	for participant in arena.actors:
		assert(participant.is_on_floor(), "All six starts have physical support")
		for other in arena.actors:
			if participant != other:
				assert(participant.position.distance_to(other.position) > 1)
	var actor = arena.player
	var route: Array[Node] = arena.get_node("Course/Route").get_children()
	assert(route.size() == 49)
	var shortcut: Array[Node] = arena.get_node("Course/InnerRoute").get_children()
	assert(shortcut.size() == 5)
	shortcut.push_front(route[16])
	shortcut.append(route[24])
	assert(route[16].position.y - route[8].position.y > 7, "The tower is a substantial climb")
	assert(route[28].position.y - route[24].position.y > 3.5, "The spiral climbs above its entrance")
	assert(route[32].position.y - route[40].position.y > 7.9, "The broken descent has real elevation loss")
	verify_structure_collisions(arena)
	var scenery: Node3D = arena.get_node("Course/AustralianCoast")
	assert(scenery.find_children("*", "CollisionObject3D", true, false).is_empty(), "Coastal art never adds gameplay collision")
	assert(scenery.get_node("Ocean").position.y < arena.fall_height - 2, "Water stays below the existing recovery plane")
	await verify_jumps(actor, route)
	await frames(4)
	assert(arena.race.returning(0))
	route.reverse()
	await verify_jumps(actor, route)
	await frames(4)
	assert(arena.race.arrivals == [0])
	route.reverse()
	arena.reset()
	await verify_jumps(actor, shortcut)
	shortcut.reverse()
	await verify_jumps(actor, shortcut)
	# Both checkpoints are physical landing surfaces; flight overhead is insufficient.
	for checkpoint_index in [16, 32]:
		arena.reset()
		await frames(8)
		actor.reset_at(route[checkpoint_index].global_position + Vector3.UP * 2)
		await frames(1)
		assert(not arena.checkpoints.has(actor))
		await frames(60)
		assert(arena.checkpoints.has(actor))
		assert(not arena.checkpoints.has(arena.actors[1]))
		actor.reset_at(Vector3(0, -8, 0))
		await frames(40)
		assert(actor.is_on_floor())
		assert(actor.global_position.distance_to(route[checkpoint_index].global_position) < 0.1)
		assert(is_equal_approx(arena.yaw, -PI * 0.5 if checkpoint_index == 16 else PI * 0.5))
		assert(actor.velocity.length() < 0.01)
	arena.reset()
	await frames(8)
	assert(arena.checkpoints.is_empty())
	assert(actor.is_on_floor() and actor.global_position.distance_to(arena.participant_start(0)) < 0.1)
	arena.queue_free()
	await frames(2)
	print("TEST_RESULT: PASS")
	quit()

func verify_structure_collisions(arena) -> void:
	var space: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
	var gate: Node3D = arena.get_node("Course/WallSlalom/S3Jump1")
	var wall := PhysicsRayQueryParameters3D.create(gate.to_global(Vector3(-3,2,.6)), gate.to_global(Vector3(3,2,.6)), 1)
	assert(not space.intersect_ray(wall).is_empty(), "Gate walls physically block lateral shortcuts")
	var opening := PhysicsRayQueryParameters3D.create(gate.to_global(Vector3(0,2,2)), gate.to_global(Vector3(0,2,-2)), 1)
	assert(space.intersect_ray(opening).is_empty(), "The center of the gate has headroom")
	var notch := PhysicsRayQueryParameters3D.create(gate.to_global(Vector3(0,3,-2)), gate.to_global(Vector3(0,-1,-2)), 1)
	assert(space.intersect_ray(notch).is_empty(), "The U platform notch is a real hole, not a bounding box")
	var ramp: Node3D = arena.get_node("Course/Rhythm/S1Jump5")
	var high := space.intersect_ray(PhysicsRayQueryParameters3D.create(ramp.to_global(Vector3(0,2,-1.6)), ramp.to_global(Vector3(0,-2,-1.6)), 1))
	var low := space.intersect_ray(PhysicsRayQueryParameters3D.create(ramp.to_global(Vector3(0,2,1.6)), ramp.to_global(Vector3(0,-2,1.6)), 1))
	assert(not high.is_empty() and not low.is_empty())
	assert(high.position.y - low.position.y > .75, "The visible ramp has matching sloped collision")

func verify_jumps(actor, route: Array[Node]) -> void:
	var settings = actor.settings
	var gravity: float = settings.gravity * settings.METERS_PER_UNIT
	var impulse: float = settings.jump_speed * settings.METERS_PER_UNIT
	for index in range(1, route.size()):
		var takeoff: Vector3 = route[index-1].global_position
		var returning: bool = actor.boosts.race.returning(actor.race_slot)
		var boosted: bool = returning and actor.boosts.gates.has(route[index-1].name)
		actor.reset_at(takeoff)
		await frames(8)
		assert(actor.is_on_floor(), "Takeoff %s supports the character hull" % route[index - 1].name)
		var delta: Vector3 = route[index].global_position - actor.global_position
		var discriminant := impulse * impulse - 2 * gravity * delta.y

		assert(boosted or discriminant > 0, "The next landing is below maximum jump height")
		var duration: float = actor.boosts.FLIGHT if boosted else (impulse + sqrt(discriminant)) / gravity
		var horizontal := Vector3(delta.x, 0, delta.z) / duration
		if returning and not boosted and horizontal.length()>settings.speed_limit:
			# Aim on the near side of the landing while respecting the same error bound.
			assert((horizontal.length()-settings.speed_limit)*duration<.45)
			horizontal = horizontal.limit_length(settings.speed_limit)
		assert(horizontal.length() <= settings.speed_limit, "Jump %s fits the existing speed cap" % route[index].name)
		actor.velocity = horizontal
		actor.jump_held = true
		await frames(2)
		actor.jump_held = false
		assert(not actor.is_on_floor())
		for tick in 130:
			await frames(1)
			if actor.is_on_floor():
				break
		assert(actor.is_on_floor(), "Jump %s lands on physical geometry" % route[index].name)
		var error: float = actor.global_position.distance_to(route[index].global_position)
		assert(error < .85, "Jump %s misses landing by %.2f m: %s vs %s" % [route[index].name, error, actor.global_position, route[index].global_position])
		var intended := false
		for hit_index in actor.get_slide_collision_count():
			var hit = actor.get_slide_collision(hit_index)
			var collider: Node = hit.get_collider()
			if hit.get_normal().y > .7 and (collider.name == route[index].name or collider.get_parent().name == route[index].name):
				intended = true
		assert(intended, "The intended landing supports the actor, not an adjacent wall or platform")
		if index % 8 == 0:
			print("Verified section ", index / 8)
