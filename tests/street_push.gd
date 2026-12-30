extends SceneTree

var arena: Node3D
var player: CharacterBody3D
var target: CharacterBody3D
var hits := 0
var started := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func click() -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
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
	arena.knockdown_chance = 0
	player = arena.player
	target = arena.actors[3]
	arena.push_landed.connect(func(_source, _target): hits += 1)
	player.push_started.connect(func(_source, _direction): started += 1)
	await pair(Vector3(1.1, 0, -0.35))
	var before := target.position
	var axis := (target.position - player.position).normalized()
	click()
	assert(player.push_direction.dot(axis) > 0.99, "A nearby front-diagonal opponent gets a small aim correction")
	await frames(5)
	assert(hits == 0, "Fast push still has a visible windup")
	await frames(12)
	assert(hits == 1 and (target.position - before).dot(axis) > 0.03, "The assisted push must make real contact and displace its target")
	assert((target.position - before).length() < 0.4 and target.health == 1, "Improved responsiveness must not increase impact strength")
	assert(player.cooldown > 0.7, "A landed push keeps its normal cooldown")
	await pair(Vector3.FORWARD * 1.1)
	click()
	target.position.z = 7
	await frames(20)
	assert(hits == 1 and player.cooldown <= 0.35, "Escaping during preparation causes a miss with a short retry delay")
	await pair(Vector3.BACK * 0.95)
	click()
	await frames(20)
	assert(hits == 1, "Assistance cannot hit behind the attacker")
	await pair(Vector3.FORWARD * 1.0)
	var scenery := arena.get_child(0)
	scenery.block("PushTestWall", Vector3(0, 1, 9.5), Vector3(2, 2, 0.1), Color.GRAY)
	await frames(3)
	click()
	await frames(20)
	assert(hits == 1, "Push assistance cannot reach through an obstacle")
	scenery.get_node("PushTestWall").queue_free()
	await frames(2)
	await pair(Vector3.FORWARD * 1.0)
	player.action_time = 0.08
	var previous_starts := started
	click()
	assert(started == previous_starts)
	await frames(9)
	assert(started == previous_starts + 1, "A slightly early click is buffered until the actor is ready")
	await pair(Vector3.FORWARD * 3.0)
	Input.action_press("forward")
	Input.action_press("sprint")
	await frames(20)
	click()
	await frames(8)
	assert(Vector2(player.velocity.x, player.velocity.z).length() > 7.0, "A running shove should retain most sprint momentum")
	Input.action_release("forward")
	Input.action_release("sprint")
	await pair(Vector3.FORWARD * 1.43)
	var previous_hits := hits
	click()
	await frames(20)
	assert(hits == previous_hits + 1, "A front opponent at the increased reach receives a real push")
	arena.pause()
	assert(arena.push_buffer_time == 0)
	arena.queue_free()
	await frames(3)
	print("TEST_RESULT: PASS")
	quit()
