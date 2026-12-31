extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	arena.countdown_seconds = 0
	root.add_child(arena)
	await create_timer(0.5).timeout
	arena.opponent.ai_controller.attack_timer = 100
	var player = arena.player
	arena.yaw = 0
	player.position = Vector3(0, 0.01, 12)
	Input.action_press("right")
	await create_timer(0.6).timeout
	assert(player.current_clip == "Jog Right", player.current_clip)
	assert(player.velocity.x > 4.5)
	Input.action_release("right")
	await create_timer(0.3).timeout
	assert(player.current_clip == "Idle")
	assert(absf(player.velocity.x) < 0.1)
	player.position = Vector3(0, 0.01, 12)
	Input.action_press("forward")
	Input.action_press("sprint")
	await create_timer(0.7).timeout
	assert(player.current_clip == "Sprint", player.current_clip)
	assert(player.velocity.z < -8)
	player.position = Vector3(0, 0.01, 12)
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	assert(player.velocity.y > 0 and player.current_clip == "Ninja Jump Start")
	Input.action_release("sprint")
	while player.velocity.y > 0:
		await physics_frame
	assert(player.current_clip == "Ninja Jump Idle")
	Input.action_press("sprint")
	while not player.is_on_floor():
		await physics_frame
	assert(player.current_clip == "Sprint", player.current_clip)
	player.position = Vector3(0, 0.01, 12)
	Input.action_release("sprint")
	await create_timer(0.3).timeout
	Input.action_press("crouch")
	await create_timer(0.4).timeout
	assert(player.current_clip == "Crouch Forward", player.current_clip)
	Input.action_release("forward")
	Input.action_release("crouch")
	await create_timer(0.3).timeout
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	assert(player.velocity.y > 0)
	assert(player.current_clip == "Jump Start", player.current_clip)
	await create_timer(1.0).timeout
	assert(player.is_on_floor())
	assert(player.current_clip in ["Idle", "Jump Land"])
	player.position = Vector3(0, 0.01, 12)
	Input.action_press("right")
	await create_timer(0.3).timeout
	Input.action_press("jump")
	await physics_frame
	await physics_frame
	Input.action_release("jump")
	assert(not player.is_on_floor())
	while player.velocity.y > 0:
		await physics_frame
	assert(player.current_clip == "Jump")
	while not player.is_on_floor():
		await physics_frame
	assert(player.current_clip == "Jog Right", player.current_clip)
	assert(player.velocity.x > 4.5)
	var ammo_before: int = player.ammo
	player.throw_released.connect(func(origin: Vector3, _velocity: Vector3):
		assert(origin.is_equal_approx(player.get_throw_origin()))
	, CONNECT_ONE_SHOT)
	player.begin_throw(Vector3(0, 8, -12))
	assert(player.current_clip == "Overhand Throw")
	assert(player.throw_delay > 0)
	await create_timer(0.5).timeout
	assert(player.throw_delay < 0)
	assert(player.ammo == ammo_before - 1)
	assert(player.throw_stride == player.animator.get_animation("Walk Right"))
	assert(player.stride_weight > 0.99 and player.stride_tracks[player.throw_stride].size() > 0)
	var knee: int = player.skeleton.find_bone("RightLeg")
	var knee_pose: Quaternion = player.skeleton.get_bone_pose_rotation(knee)
	await create_timer(0.12).timeout
	assert(knee_pose.angle_to(player.skeleton.get_bone_pose_rotation(knee)) > 0.01)
	Input.action_release("right")
	await create_timer(0.4).timeout
	player.begin_throw(Vector3(0, 8, -12))
	await create_timer(0.15).timeout
	assert(player.current_clip == "Overhand Throw" and player.stride_weight == 0.0)
	player.take_hit()
	assert(player.current_clip == "Hit Chest")
	for i in range(2):
		player.take_hit()
	assert(player.current_clip == "Death 01")
	assert(arena.opponent.current_clip == "Celebration")
	print("PASS: directional locomotion, braking, sprint, crouch, jump, throw timing, hit, death, celebration")
	print("TEST_RESULT: PASS")
	quit(0)
