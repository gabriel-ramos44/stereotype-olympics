extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for tick in count:
		await physics_frame

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	world.add_child(floor_body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(20,1,20)
	collision.shape = shape
	collision.position.y = -.5
	floor_body.add_child(collision)
	var actor = preload("res://scripts/minigames/kangaroo/kangaroo_actor.gd").new()
	var other = preload("res://scripts/minigames/kangaroo/kangaroo_actor.gd").new()
	world.add_child(actor)
	world.add_child(other)
	assert(actor.mounted_contact.get_child_count() == 1)
	assert(not actor.mounted_contact.has_node("Tail"))
	for pose in [Vector2(0,0),Vector2(PI*.5,PI*.5),Vector2(PI,PI),Vector2(0,PI*.5),Vector2(0,PI)]:
		var yaw: float = pose.x
		var contact_distances: Array[float] = []
		for direction in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK,Vector3(-1,0,-1).normalized(),Vector3(1,0,1).normalized()]:
			actor.view_yaw = yaw
			other.view_yaw = pose.y
			actor.team_id = 0
			other.team_id = contact_distances.size()%2
			actor.reset_at(direction*3+Vector3.UP*.02)
			other.reset_at(Vector3.UP*.02)
			await frames(8)
			var local_direction: Vector3 = Basis(Vector3.UP,yaw).inverse()*(-direction)
			actor.move_input = Vector2(local_direction.x,-local_direction.z)
			var first_contact := false
			for tick in 120:
				await frames(1)
				for hit in actor.mounted_contact.get_slide_collision_count():
					if actor.mounted_contact.get_slide_collision(hit).get_collider() == other.mounted_contact:
						first_contact = true
				if first_contact:
					break
			assert(first_contact, "Approaching the mounted character makes physical contact")
			var distance: float = (actor.position-other.position).dot(direction)
			var separation: float = Vector2(actor.position.x-other.position.x,actor.position.z-other.position.z).length()
			var core_a: Vector3 = actor.mounted_contact.to_global(Vector3(0,.95,-.18))
			var core_b: Vector3 = other.mounted_contact.to_global(Vector3(0,.95,-.18))
			assert(Vector2(core_a.x-core_b.x,core_a.z-core_b.z).length() > .74, "The rounded body volumes do not overlap")
			assert(separation > .35 and separation < 1.2 and distance > .1, "Arcade body contact stays close to the core")
			var collided := false
			for index in actor.mounted_contact.get_slide_collision_count():
				if actor.mounted_contact.get_slide_collision(index).get_collider() == other.mounted_contact:
					collided = true
			assert(collided, "Contact is a real collision with the mounted participant")
			contact_distances.append(distance)
			actor.move_input = -actor.move_input
			await frames(35)
			assert((actor.position-other.position).dot(direction) > distance+.4, "Players can move away after contact")
		if is_equal_approx(pose.x,pose.y):
			assert(absf(contact_distances[0]-contact_distances[1]) < .08, "Mirrored lateral approaches have matching separation")
			assert(absf(contact_distances[2]-contact_distances[3]) < .08, "Mirrored longitudinal approaches have matching separation")
	# An offset approach should brush past instead of hooking on anatomical parts.
	for side in [-1,1]:
		actor.view_yaw = 0
		other.view_yaw = 0
		actor.reset_at(Vector3(-2,.02,side*.56))
		other.reset_at(Vector3(0,.02,0))
		await frames(8)
		actor.move_input = Vector2.RIGHT
		var touched := false
		for tick in 100:
			await frames(1)
			touched = touched or actor.mounted_contact.get_slide_collision_count() > 0
		assert(touched, "A glancing crossing still interferes with the other participant")
		assert(actor.position.x > 1, "Rounded contact lets a participant slide past either side")
	# Directly entering another player's path still blocks forward movement.
	actor.reset_at(Vector3(-2,.02,0))
	other.reset_at(Vector3(0,.02,0))
	await frames(8)
	actor.move_input = Vector2.RIGHT
	await frames(100)
	assert(actor.position.x < -.70, "A centered approach remains obstructed")
	world.queue_free()
	await frames(2)
	print("TEST_RESULT: PASS")
	quit()



