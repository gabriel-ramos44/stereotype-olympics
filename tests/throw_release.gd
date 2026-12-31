extends SceneTree
var released: Array = []
var blocked_count := 0
func _initialize():
	call_deferred("run")
func run():
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	arena.countdown_seconds = 0
	arena.set_process_unhandled_input(false)
	root.add_child(arena)
	await create_timer(0.3).timeout
	var actor = arena.player
	actor.position = Vector3(0, 0.01, 12)
	arena.opponent.set_physics_process(false)
	actor.set_physics_process(false)
	actor.animator.active = false
	assert(actor.animator.get_animation_library("") == arena.opponent.animator.get_animation_library(""), "Animation library must be shared")
	actor.throw_released.connect(func(origin: Vector3, velocity: Vector3): released.append([origin, velocity]))
	actor.throw_blocked.connect(func(_point: Vector3): blocked_count += 1)
	var target := Vector3(0, 1, -6)
	var duration := 1.3
	actor.begin_targeted_throw(target, duration)
	assert(released.is_empty(), "No projectile during wind-up")
	actor.position.x += 1.0
	var release_origin: Vector3 = actor.get_throw_origin()
	actor._physics_process(0.43)
	assert(released.size() == 1, "One projectile after wind-up")
	assert(released[0][0].distance_to(release_origin) < 0.001)
	var endpoint: Vector3 = released[0][0] + released[0][1] * duration + Vector3.DOWN * arena.Projectile.GRAVITY * 0.5 * duration * duration
	assert(endpoint.distance_to(target) < 0.001, "Arc must reach chosen target despite changed release origin")
	assert(actor.ammo == 3)
	for child in arena.get_children():
		if child.get_script() == arena.Projectile:
			child.queue_free()
	actor.velocity = Vector3.ZERO
	actor.action_time = 0
	var hand: Vector3 = actor.get_throw_origin()
	var chest: Vector3 = actor.position + Vector3.UP * 0.8
	arena.block(chest.lerp(hand, 0.5), Vector3.ONE * 0.12, Color.WHITE)
	await physics_frame
	await physics_frame
	actor.begin_throw(Vector3(0, 6, -12))
	actor._physics_process(0.43)
	assert(released.size() == 1, "Wall must suppress a new projectile")
	assert(blocked_count == 1, "Wall impact event must be emitted")
	assert(actor.ammo == 2, "A blocked release still consumes one charge")
	print("PASS: shared animations, delayed release, actual-origin ballistic target, wall suppression and ammo")
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit(0)
