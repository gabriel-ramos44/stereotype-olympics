extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	seed(51)
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	arena.countdown_seconds = 0
	root.add_child(arena)
	await create_timer(0.3).timeout
	arena.opponent.set_physics_process(false)
	var player = arena.player
	print("HAND BONE ", player.skeleton.find_bone("RightHand"), " ORIGIN ",player.get_throw_origin())
	assert(player.skeleton.find_bone("RightHand") >= 0)
	var original_yaw: float = arena.yaw
	var original_pitch: float = arena.pitch
	player.receive_projectile(player.position + Vector3.UP * 0.8)
	assert(arena.shake_remaining == 0, "Chest hit must not shake")
	assert(player.health == 2)
	player.receive_projectile(player.position + Vector3.UP * 1.65)
	assert(player.health == 1, "Head hit must keep normal damage")
	assert(arena.shake_remaining > 0)
	assert(player.current_clip == "Hit Head")
	await create_timer(0.4).timeout
	assert(arena.shake_remaining == 0)
	assert(arena.yaw == original_yaw and arena.pitch == original_pitch)
	assert(arena.camera.rotation.z == 0)
	# Release must wait for the hand gesture and not spawn through a wall.
	player.begin_throw(Vector3(0, 5, -10))
	assert(player.throw_delay > 0)
	await create_timer(0.5).timeout
	assert(player.throw_delay < 0)
	# Exercise AI decisions and attacks without killing the player.
	player.health = 100
	arena.opponent.set_physics_process(true)
	arena.opponent.ai_controller.attack_timer = 0.1
	var previous_goal: Vector3 = arena.opponent.ai_controller.ai_goal
	await create_timer(5.0).timeout
	assert(arena.opponent.ai_controller.ai_goal != previous_goal)
	assert(arena.opponent.position.x >= arena.environment_builder.PLAY_AREA.position.x and arena.opponent.position.x <= arena.environment_builder.PLAY_AREA.end.x)
	print("PASS: hand origin, head/body classification, equal damage, camera recovery, timed release, AI movement")
	print("TEST_RESULT: PASS")
	quit(0)
