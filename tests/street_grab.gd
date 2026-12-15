extends SceneTree

var arena: Node3D
var player: CharacterBody3D
var target: CharacterBody3D

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func button(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	arena._unhandled_input(event)

func pair(offset: Vector3) -> void:
	arena.reset_positions()
	await frames(3)
	for i in arena.actors.size():
		arena.actors[i].position = Vector3(-8 + i * 2, 0.02, 11.5)
	await frames(3)
	player.position = Vector3(0, 0.02, 10)
	target.position = player.position + offset
	await frames(5)

func run() -> void:
	arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.team_size = 3
	arena.section_count = 1
	root.add_child(arena)
	arena.start()
	arena.set_bots_enabled(false)
	arena.traffic.set_physics_process(false)
	for bot in arena.bots:
		bot.set_physics_process(false)
	player = arena.player
	target = arena.actors[3]
	await pair(Vector3.RIGHT * 0.77)
	button(true)
	await frames(7)
	assert(player.grab.target == target, "A close side target is acquired quickly: p=%s t=%s hold=%s prep=%s floor=%s / %s cooldown=%s" % [player.position, target.position, player.grab.target, player.grab.windup_time, player.is_on_floor(), target.is_on_floor(), player.grab.cooldown])
	button(false)
	assert(not player.grab.busy() and not target.grab.busy())
	await pair(Vector3.FORWARD * 1.1)
	var from := player.position
	button(true)
	await frames(3)
	assert(not player.grab.is_holding(), "Assistance cannot attach at a distance")
	await frames(17)
	assert(player.grab.target == target and player.position.distance_to(target.position) < 0.81, "Physical approach must establish real hand contact")
	assert(player.position.distance_to(from) > 0.2 and player.position.distance_to(from) < 0.55)
	button(false)
	await pair(Vector3.FORWARD * 2.0)
	button(true)
	await frames(12)
	assert(not player.grab.is_holding() and player.grab.cooldown <= 0.11, "An empty attempt should not impose the old long cooldown")
	target.position = player.position + Vector3.FORWARD * 1.0
	await frames(25)
	assert(player.grab.target == target, "Holding the button retries when an opponent enters reach")
	button(false)
	await pair(Vector3.FORWARD * 0.75)
	button(true)
	await frames(8)
	assert(player.grab.target == target)
	var holder_from := player.position
	var victim_from := target.position
	var pull: Vector3 = arena.camera.ground_direction(Vector2(0, 1))
	var previous_holder := player.position
	var previous_victim := target.position
	# The victim tries moving against the pull; movement remains collision based.
	target.view_yaw = 0
	target.move_input = Vector2(0, -1)
	Input.action_press("back")
	for i in 25:
		await physics_frame
		assert(player.position.distance_to(previous_holder) < 0.16 and target.position.distance_to(previous_victim) < 0.16, "Pulling cannot teleport either participant")
		previous_holder = player.position
		previous_victim = target.position
	Input.action_release("back")
	target.move_input = Vector2.ZERO
	assert(player.grab.is_holding(), "Moving away while holding must pull rather than break the grip")
	assert((player.position - holder_from).dot(pull) > 0.25 and (target.position - victim_from).dot(pull) > 0.25, "Both bodies must actually move along the holder's pull")
	assert(player.position.distance_to(target.position) < 0.83, "Pulling keeps hands close enough for contact")
	button(false)
	await pair(Vector3.FORWARD * 1.1)
	var scenery := arena.get_child(0)
	scenery.block("AssistWall", Vector3(0, 1, 9.45), Vector3(2, 2, 0.1), Color.GRAY)
	await frames(3)
	var blocked_from := player.position
	button(true)
	await frames(25)
	assert(not player.grab.is_holding() and player.position.distance_to(blocked_from) < 0.1, "Approach cannot acquire or move through a wall")
	button(false)
	scenery.get_node("AssistWall").queue_free()
	await frames(2)
	await pair(Vector3.FORWARD * 1.1)
	button(true)
	button(false)
	await frames(25)
	assert(not player.grab.is_holding() and not arena.grab_button_held, "Releasing cancels the assisted retry window")
	button(true)
	arena.pause()
	assert(not arena.grab_button_held and not player.grab.busy())
	arena.queue_free()
	await frames(3)
	print("TEST_RESULT: PASS")
	quit()
