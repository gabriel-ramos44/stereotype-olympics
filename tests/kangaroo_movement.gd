extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var settings = preload("res://scripts/minigames/kangaroo/kangaroo_movement.gd").new()
	for sideways in [-.18,.18]:
		var running: Vector3 = settings.accelerate(Vector3(sideways,0,0),Vector3.FORWARD,6.35,false,.01)
		assert(absf(running.x) < .001 and running.z < 0, "Forward input cancels a small ground-side residue immediately")
		var hopping: Vector3 = settings.begin_jump(Vector3(sideways,0,0),Vector3.FORWARD,1)
		assert(absf(hopping.x) < .001 and hopping.z < 0, "Starting a hop from near rest follows the requested direction")
	for direction in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		for airborne in [false, true]:
			var velocity: Vector3 = direction * 6.35
			for tick in 110:
				velocity = settings.accelerate(velocity, -direction, 6.35, airborne, .01)
				assert(velocity.cross(direction).length() < .00001, "Opposite input cannot introduce a semicircle")
			assert(velocity.dot(direction) < -6.3, "All four directions reverse on ground and in air")
	var arena = preload("res://tests/fixtures/kangaroo_fixture.gd").create()
	arena.capture_mouse = false
	arena.show_riders = false
	arena.team_size = 3
	root.add_child(arena)
	var actor = arena.player
	await frames(5)
	actor.move_input = Vector2(0, 1)
	await frames(60)
	var run_speed := Vector2(actor.velocity.x, actor.velocity.z).length()
	assert(run_speed > 6 and run_speed < 6.36, "Ordinary forward movement reaches running speed")
	actor.jump_held = true
	var start: Vector3 = actor.position
	for i in 550:
		await frames(1)
		assert(Vector2(actor.velocity.x, actor.velocity.z).length() <= 10.501, "Hop speed is capped")
	assert(-actor.velocity.z > 10 and actor.position.z < start.z - 40, "Holding forward and jump gains speed with actual displacement, no strafe needed")
	for i in 60:
		actor.view_yaw += 0.004
		await frames(1)
	assert(Vector2(actor.velocity.x, actor.velocity.z).length() > 10, "Gentle steering keeps momentum")
	actor.move_input = Vector2(0, -1)
	var minimum := 100.0
	for i in 80:
		await frames(1)
		minimum = minf(minimum, Vector2(actor.velocity.x, actor.velocity.z).length())
	assert(minimum < 8 and actor.velocity.z > 0, "Sharp turn loses speed and redirects without mouse strafing")
	actor.jump_held = false
	actor.move_input = Vector2.ZERO
	await frames(160)
	assert(actor.is_on_floor() and actor.velocity.length() < 0.01, "Release lands and brakes")
	actor.reset_at(Vector3(0, 0.02, 0))
	await frames(5)
	actor.jump_held = true
	await frames(160)
	assert(Vector2(actor.position.x, actor.position.z).length() < 0.01, "Stationary hopping cannot manufacture horizontal momentum")
	assert(arena.actors.size() == 6, "Arcade profile supports the full actor roster")
	for yaw in [0.0,PI*.5]:
		for hopping in [false,true]:
			actor.view_yaw = yaw
			actor.reset_at(Vector3(0,.02,0))
			await frames(5)
			var heading := Basis(Vector3.UP,yaw)
			actor.velocity = heading*Vector3(.18,0,0)
			actor.move_input = Vector2(0,1)
			actor.jump_held = hopping
			var origin: Vector3 = actor.global_position
			await frames(3)
			var travel: Vector3 = heading.inverse()*(actor.global_position-origin)
			assert(absf(travel.x) < .001 and travel.z < 0, "Forward starts stay straight through both physics bodies and camera headings")
	arena.queue_free()
	await frames(2)
	print("TEST_RESULT: PASS")
	quit()

