extends SceneTree

var jumps := 0
var landings := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var sandbox = load("res://scenes/kangaroo_bhop.tscn").instantiate()
	sandbox.capture_mouse = false
	sandbox.show_riders = false
	sandbox.team_size = 3
	root.add_child(sandbox)
	var actor = sandbox.player
	actor.jumped.connect(func(): jumps += 1)
	actor.landed.connect(func(): landings += 1)
	await frames(5)
	assert(sandbox.actors.size() == 6 and actor.is_on_floor(), "Six registered actors settle on real floor")
	actor.move_input = Vector2(0, 1)
	await frames(100)
	assert(absf(actor.velocity.z + 6.35) < 0.001 and actor.position.z < -4, "Ground acceleration reaches 250 units/s and moves body")
	actor.move_input = Vector2.ZERO
	await frames(100)
	assert(actor.velocity.length() < 0.001, "Ground friction stops body")
	actor.velocity = Vector3(12.7, 0, 0)
	actor.jump_held = true
	var origin: Vector3 = actor.position
	var peak := 0.0
	for i in 250:
		await frames(1)
		peak = maxf(peak, actor.position.y)
		assert(absf(actor.velocity.x - 12.7) < 0.002, "Autobhop and airtime preserve overspeed without input")
	assert(jumps >= 3 and landings >= 3 and peak > 1.35 and peak < 1.55, "Held jump produces repeated actual takeoffs and Source-height apex")
	assert(actor.position.x > origin.x + 29, "Momentum causes real displacement")
	actor.jump_held = false
	await frames(180)
	assert(actor.is_on_floor() and actor.velocity.length() < 0.01, "Releasing jump lands and restores friction")
	actor.reset_at(Vector3(0, 4, 0))
	actor.velocity = Vector3(6.35, 0, 0)
	actor.move_input = Vector2(0, 1)
	await frames(2)
	assert(actor.velocity.x > 6.34 and absf(actor.velocity.z + 0.762) < 0.001, "Air cap limits projection to 30 units, preserves perpendicular momentum")
	# Hold an optimal perpendicular wish direction to measure actual strafe gain.
	actor.reset_at(Vector3(0, 0.02, 0))
	await frames(5)
	actor.velocity = Vector3(6.35, 0, 0)
	actor.jump_held = true
	for i in 200:
		var horizontal := Vector3(actor.velocity.x, 0, actor.velocity.z)
		var wish := Vector3(horizontal.z, 0, -horizontal.x).normalized()
		actor.view_yaw = atan2(-wish.x, -wish.z)
		actor.move_input = Vector2(0, 1)
		await frames(1)
	assert(Vector2(actor.velocity.x, actor.velocity.z).length() > 11, "Air strafing gains speed beyond running limit across landings")
	# A real wall must clip horizontal travel, rather than letting stored speed pass through.
	actor.jump_held = false
	actor.move_input = Vector2.ZERO
	actor.reset_at(Vector3(0, 0.02, 0))
	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 10, 20)
	collision.shape = box
	wall.add_child(collision)
	sandbox.add_child(wall)
	wall.position = Vector3(3, 4, 0)
	await frames(5)
	actor.velocity = Vector3(20, 0, 0)
	actor.jump_held = true
	await frames(25)
	assert(actor.position.x < 2.11 and absf(actor.velocity.x) < 0.001, "Swept hull collides with wall and clips blocked velocity")
	sandbox.queue_free()
	await frames(2)
	print("TEST_RESULT: PASS")
	quit()
