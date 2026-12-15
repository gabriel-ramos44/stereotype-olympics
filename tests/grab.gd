extends SceneTree

var arena: Node3D
var player: CharacterBody3D
var target: CharacterBody3D
var third: CharacterBody3D

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func reset_pair() -> void:
	arena.reset_positions()
	for i in arena.actors.size():
		arena.actors[i].position = Vector3(-7 + i * 2, 0.02, -6)
	player.position = Vector3(0, 0.02, 2)
	target.position = Vector3(0, 0.02, 1.23)
	await frames(4)

func run() -> void:
	arena = load("res://scripts/minigames/push/push_arena.gd").new()
	arena.team_size = 3
	root.add_child(arena)
	arena.knockdown_chance = 0
	arena.start()
	arena.set_bots_enabled(false)
	# Stop bot input so this suite can measure both runners' own desired movement.
	for bot in arena.bots:
		bot.set_physics_process(false)
	player = arena.player
	target = arena.actors[3]
	third = arena.actors[1]
	await reset_pair()
	assert(player.grab.request())
	assert(not player.request_push() and not player.grab.request(), "Cannot overlap actions")
	await frames(5)
	assert(not player.grab.is_holding(), "Contact requires windup")
	await frames(9)
	assert(player.grab.target == target and target.grab.holder == player, "A real contact reserves both endpoints")
	assert(not target.request_push() and not target.grab.request())
	assert(not third.grab.attach(target), "Another holder cannot take the same participant")
	# Both retain steering but lose sprint. No teleport or rigid joint pulls a body.
	var from := target.position
	target.move_input = Vector2.RIGHT
	target.wants_sprint = true
	await frames(7)
	assert(absf(target.position.x - from.x) > 0.04 and absf(target.velocity.x) < 3.1, "Grab actually slows a moving victim without disabling steering")
	player.grab.release()
	assert(not player.grab.is_holding() and not target.grab.is_held())
	assert(target.grab.protection > 0 and not third.grab.attach(target), "Released participant gets protection")
	assert(not player.grab.request(), "Attempt cooldown survives manual release")
	target.move_input = Vector2.ZERO
	await reset_pair()
	player.grab.request()
	await frames(14)
	await frames(55)
	assert(player.grab.is_holding(), "Hold now lasts beyond the old 0.85-second limit")
	await frames(65)
	assert(not player.grab.is_holding() and target.grab.protection > 0, "Maximum duration releases both actors")
	await reset_pair()
	player.grab.request()
	await frames(14)
	target.position = Vector3(0, 0.02, -2)
	await frames(10)
	assert(not player.grab.is_holding(), "Distance breaks the grip")
	await reset_pair()
	player.grab.request()
	await frames(14)
	arena.camera.yaw = PI
	await frames(3)
	assert(player.grab.is_holding(), "Looking away no longer breaks the grip")
	await reset_pair()
	player.grab.request()
	await frames(14)
	target.view_yaw = 0
	target.move_input = Vector2(0, -1)
	Input.action_press("back")
	await frames(30)
	Input.action_release("back")
	target.move_input = Vector2.ZERO
	assert(player.grab.is_holding() and player.position.distance_to(target.position) < 0.81, "Opposite movement keeps bodies within actual hand contact")
	await reset_pair()
	player.grab.request()
	await frames(14)
	assert(target.receive_push(third, Vector3.LEFT), "Another opponent can interrupt the victim")
	assert(not player.grab.is_holding() and not target.grab.is_held())
	await reset_pair()
	player.grab.request()
	await frames(14)
	assert(player.receive_push(target, Vector3.BACK), "A hit on the holder releases the grip")
	assert(not player.grab.is_holding() and not target.grab.is_held())
	await reset_pair()
	var scenery := arena.get_child(0)
	scenery.block("GrabTestWall", Vector3(0, 1, 1.47), Vector3(2, 2, 0.1), Color.GRAY)
	await frames(3)
	player.grab.request()
	await frames(14)
	assert(not player.grab.is_holding(), "Cannot grab through geometry")
	scenery.get_node("GrabTestWall").queue_free()
	await frames(2)
	await reset_pair()
	player.grab.request()
	await frames(14)
	scenery.block("GrabBreakWall", Vector3(0, 1, 1.47), Vector3(2, 2, 0.1), Color.GRAY)
	await frames(3)
	assert(not player.grab.is_holding(), "New obstruction breaks an existing grip")
	scenery.get_node("GrabBreakWall").queue_free()
	await frames(2)
	await reset_pair()
	player.grab.request()
	await frames(14)
	arena.pause()
	assert(not player.grab.is_holding() and not target.grab.is_held(), "Pause/focus loss safely lets go")
	arena.start()
	await reset_pair()
	player.grab.request()
	await frames(14)
	arena.reset_positions()
	assert(not player.grab.busy() and not target.grab.busy() and player.grab.cooldown == 0)
	await reset_pair()
	# Only allies in reach: no grip and no damage.
	target.position.z = -5
	third.position = Vector3(0, 0.02, 1.23)
	await frames(3)
	player.grab.request()
	await frames(14)
	assert(not player.grab.is_holding(), "Allied grapples are disabled")
	await reset_pair()
	target.position = Vector3(0, 0.02, 0.95)
	await frames(3)
	player.grab.request()
	await frames(14)
	assert(not player.grab.is_holding(), "The old long-distance hold must now miss when hands cannot reach")
	await reset_pair()
	player.grab.request()
	player.grab.release()
	await frames(14)
	assert(not player.grab.is_holding(), "Releasing during windup cancels the attempt")
	await reset_pair()
	player.grab.request()
	await frames(14)
	arena.actors.erase(target)
	target.queue_free()
	await frames(3)
	assert(not player.grab.is_holding(), "Removing the victim safely releases the holder")
	arena.queue_free()
	await frames(3)
	# A bot must execute a real hold using the same action component.
	arena = load("res://scripts/minigames/push/push_arena.gd").new()
	root.add_child(arena)
	arena.knockdown_chance = 0
	arena.start()
	arena.bots[0].prefer_grab = true
	var bot_held := [false]
	arena.actors[1].grab.hold_started.connect(func(_target): bot_held[0] = true)
	await frames(180)
	assert(bot_held[0], "Bot approaches and performs a real grab")
	arena.queue_free()
	await frames(3)
	print("TEST_RESULT: PASS")
	quit()

