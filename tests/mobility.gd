extends SceneTree
var arena
var player
func _initialize() -> void:
	call_deferred("run")
func wait_frames(count: int) -> void:
	for i in count:
		await physics_frame
func tap(action: String) -> void:
	Input.action_press(action)
	await wait_frames(2)
	Input.action_release(action)
func screenshot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/" + label + ".png")
func run() -> void:
	arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	arena.countdown_seconds = 0
	root.add_child(arena)
	await wait_frames(20)
	player = arena.player
	arena.yaw = 0
	player.position = Vector3(0, 0.01, 10)
	arena.opponent.set_physics_process(false)
	var start: Vector3 = player.position
	await tap("dodge_left")
	assert(player.mobility == "Dodge Left")
	assert(not player.can_throw())
	await wait_frames(7)
	await screenshot("dodge-preview")
	await wait_frames(22)
	assert(player.position.x < start.x - 3.0)
	assert(player.mobility.is_empty())
	assert(absf(player.velocity.x) < 0.05, "Released dodge must finish at rest")
	await tap("dodge_right")
	assert(player.mobility.is_empty(), "Cooldown must prevent repeated dodges")
	await wait_frames(70)
	Input.action_press("forward")
	await tap("dodge_right")
	while player.mobility_time > 0.08:
		await wait_frames(1)
	assert(player.current_clip == "Jog Forward", "Dodge must blend into the held direction before it ends")
	while not player.mobility.is_empty():
		await wait_frames(1)
	assert(absf(player.velocity.x) < 0.05 and absf(player.velocity.z + 5) < 0.1)
	Input.action_release("forward")
	await wait_frames(70)
	Input.action_press("forward")
	await tap("roll")
	Input.action_release("forward")
	assert(player.mobility == "Roll")
	assert(player.body_shape.shape.height < 1.0)
	await wait_frames(12)
	await screenshot("roll-preview")
	while player.mobility_time > player.mobility_duration * 0.32:
		await wait_frames(1)
	assert(player.current_clip == "Idle" and player.mobility == "Roll")
	var planted_position: Vector3 = player.position
	while not player.mobility.is_empty():
		await wait_frames(1)
	assert(player.position.distance_to(planted_position) < 0.03, "Planted feet must stay in place during roll recovery")
	assert(Vector2(player.velocity.x, player.velocity.z).length() < 0.05, "Roll must brake before idle")
	var recovered_position: Vector3 = player.position
	await wait_frames(12)
	assert(player.position.distance_to(recovered_position) < 0.03, "No post-roll drift")
	assert(player.current_clip == "Idle")
	assert(player.body_shape.shape.height > 1.7)
	# Holding movement should recover directly into locomotion, without stopping.
	player.position = Vector3(0, 0.01, 10)
	player.velocity = Vector3.ZERO
	player.mobility_cooldown = 0
	await wait_frames(4)
	Input.action_press("forward")
	await tap("roll")
	while player.mobility_time > player.mobility_duration * 0.32:
		await wait_frames(1)
	assert(player.current_clip == "Jog Forward", "Held movement must resume as the feet plant")
	while not player.mobility.is_empty():
		await wait_frames(1)
	assert(absf(player.velocity.z + 5.0) < 0.1, "Roll must recover into held movement")
	assert(player.current_clip == "Jog Forward", player.current_clip)
	Input.action_release("forward")
	await wait_frames(100)
	player.position = Vector3(0, 0.01, 10)
	player.velocity = Vector3.ZERO
	await wait_frames(4)
	Input.action_press("forward")
	Input.action_press("sprint")
	await wait_frames(25)
	await tap("crouch")
	assert(player.mobility == "Slide", player.mobility)
	Input.action_release("sprint")
	Input.action_release("forward")
	await wait_frames(15)
	await screenshot("slide-preview")
	await wait_frames(55)
	assert(player.mobility.is_empty())
	# Low overhead geometry must keep the capsule crouched until clear.
	player.position = Vector3(0, 0.01, 12)
	player.velocity = Vector3.ZERO
	player.set_low_profile(true)
	arena.block(Vector3(0, 1.55, 12), Vector3(2, 0.3, 2), Color.WHITE)
	await wait_frames(4)
	assert(not player.can_stand())
	assert(player.body_shape.shape.height < 1.0)
	player.position.x = 3
	await wait_frames(5)
	assert(player.can_stand())
	assert(player.body_shape.shape.height > 1.7)
	# Dodging toward a wall cannot pass through it.
	player.position = Vector3(17.0, 0.01, 10)
	var wall_ray := PhysicsRayQueryParameters3D.create(Vector3(17, 1, 10), Vector3(22, 1, 10), 1)
	var wall_hit = player.get_world_3d().direct_space_state.intersect_ray(wall_ray)
	assert(not wall_hit.is_empty(), "Visible facade must close the lane")
	player.mobility_cooldown = 0
	await wait_frames(4)
	await tap("dodge_right")
	await wait_frames(30)
	assert(player.position.x <= wall_hit.position.x - 0.35, "Dodge must stop at the actual facade")
	assert(player.mobility.is_empty())
	# A hit interrupts a maneuver and still inflicts damage.
	player.mobility_cooldown = 0
	await tap("dodge_left")
	player.take_hit()
	assert(player.health == 2)
	assert(player.mobility.is_empty())
	print("PASS: dodge distance, cooldown, roll, slide, capsule clearance, wall collision, hit interruption")
	arena.queue_free()
	await create_timer(0.35).timeout
	print("TEST_RESULT: PASS")
	quit(0)
