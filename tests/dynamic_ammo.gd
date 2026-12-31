extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	seed(7)
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	arena.countdown_seconds = 0
	root.add_child(arena)
	arena.player.set_physics_process(false)
	arena.opponent.set_physics_process(false)
	await create_timer(0.2).timeout
	var director = arena.get_node("AmmoDirector")
	assert(arena.environment_builder.get_ammo_positions().size() == 8)
	for pickup in arena.pickups:
		assert(pickup.selected and pickup.cooldown > 0 and pickup.display.visible)
		assert(director.safe(pickup.position, pickup))
	var first = arena.pickups[0]
	var old_position: Vector3 = first.position
	# A player entering the preview prevents an unsafe activation.
	arena.player.position = old_position
	await create_timer(1.6).timeout
	assert(first.position != old_position or not first.was_available)
	arena.player.position = Vector3(-13.5, 0, 0)
	await create_timer(2).timeout
	for pickup in arena.pickups:
		assert(pickup.was_available)
		assert(director.safe(pickup.position, pickup))
	var stable: Vector3 = first.position
	await create_timer(0.2).timeout
	assert(first.position == stable, "Available pickups cannot teleport")
	# With every candidate excluded, selection must fail rather than relax safety.
	for pickup in arena.pickups:
		pickup.display.hide()
	arena.player.position = Vector3.ZERO
	var blocked: Vector3 = arena.environment_builder.get_ammo_positions()[0]
	arena.player.position = blocked
	assert(not director.safe(blocked, first))
	director.set_physics_process(false)
	for at in arena.environment_builder.get_ammo_positions():
		arena.block(at + Vector3.UP, Vector3(2, 2, 2), Color.WHITE)
	await physics_frame
	await physics_frame
	assert(not director.choose(first), "Never relax safety when every candidate is blocked")
	print("PASS: eight candidates, spaced previews, player exclusion at activation, stable active pickups")
	print("TEST_RESULT: PASS")
	quit(0)
