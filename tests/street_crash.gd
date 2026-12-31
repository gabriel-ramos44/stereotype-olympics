extends SceneTree

var arena: Node3D
var player: CharacterBody3D
var target: CharacterBody3D
var respawns := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.team_size = 3
	arena.section_count = 1
	root.add_child(arena)
	arena.start()
	arena.set_bots_enabled(false)
	arena.traffic.set_physics_process(false)
	player = arena.player
	target = arena.actors[3]
	arena.runner_respawned.connect(func(_actor): respawns += 1)
	await frames(5)
	player.position = Vector3(0, 0.02, 3)
	var from := player.position
	arena.on_vehicle_hit(player, Vector3.RIGHT, 12.0)
	assert(arena.is_crashed(player) and player.position == from and not player.active)
	assert(player.current_clip.begins_with("Traffic Fall") and player.push_pose.crash_fall)
	assert(not player.request_push() and not player.grab.request() and not arena.can_vehicle_hit(player))
	assert(player.collision_layer == 0 and player.collision_mask == 1, "Fallen runners collide with the world, not other runners")
	await frames(30)
	assert(respawns == 0 and player.position.x > from.x + 0.2 and player.position.z < 9, "Impact causes real physical displacement before the delayed respawn")
	var elapsed: float = arena.crashes[player].elapsed
	var paused_position := player.position
	arena.pause()
	await frames(15)
	assert(arena.crashes[player].elapsed == elapsed and player.position == paused_position, "Pause freezes the crash")
	arena.start()
	assert(not player.active, "Resume cannot reactivate a runner who is still fallen")
	await frames(50)
	assert(respawns == 1 and not arena.is_crashed(player) and player.position.z > 9)
	assert(player.active and player.collision_layer == 2 and player.collision_mask == 3 and player.body_shape.shape.height > 1.7)
	assert(not player.push_pose.crash_fall and arena.hit_protection[player] > 0, "Respawn restores presentation and grants protection")
	# Pending impacts are canceled by reset, never respawned a second time later.
	arena.reset_positions()
	await frames(3)
	player.position = Vector3(0, 0.02, 3)
	arena.on_vehicle_hit(player, Vector3.LEFT, 8.0)
	await frames(8)
	arena.reset_positions()
	await frames(85)
	assert(respawns == 1 and not arena.is_crashed(player) and not player.push_pose.crash_fall)
	# A fallen body cannot win by sliding over the finish, but a teammate still can.
	arena.reset_positions()
	player.position = Vector3(0, 0.02, -13.4)
	arena.on_vehicle_hit(player, Vector3.FORWARD, 11.0)
	player.position.z = -14
	arena.check_finish()
	assert(not arena.finished, "Impact slide cannot count as crossing")
	arena.actors[1].position.z = -14
	arena.check_finish()
	assert(arena.arrivals == [1] and not arena.finished)
	arena.time_left = 0.0
	arena.check_finish()
	assert(arena.finished and arena.standings[0] == 1 and arena.is_crashed(player))
	await frames(90)
	assert(respawns == 1, "A result cancels any delayed respawn until replay")
	arena.start()
	assert(not arena.is_crashed(player) and player.active and player.position.z > 9)
	# Hitting either side of a grip releases the pair before the fall starts.
	for i in arena.actors.size():
		arena.actors[i].position = Vector3(-8 + i * 2, 0.02, 11.5)
	await frames(3)
	player.position = Vector3(0, 0.02, 10)
	target.position = Vector3(0, 0.02, 9.25)
	await frames(4)
	assert(player.grab.request())
	await frames(8)
	assert(player.grab.is_holding())
	arena.on_vehicle_hit(target, Vector3.RIGHT, 9.0)
	assert(not player.grab.is_holding() and not target.grab.is_held() and arena.is_crashed(target))
	arena.queue_free()
	await frames(3)
	print("TEST_RESULT: PASS")
	quit()
