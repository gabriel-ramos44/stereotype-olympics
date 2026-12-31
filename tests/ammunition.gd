extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	arena.countdown_seconds = 0
	root.add_child(arena)
	await create_timer(0.25).timeout
	arena.get_node("AmmoDirector").set_physics_process(false)
	for pickup in arena.pickups:
		pickup.dynamic_spawn = false
		pickup.selected = true
		pickup.cooldown = 0
		pickup.display.show()
		pickup.update_availability()
	var player = arena.player
	var rival = arena.opponent
	rival.set_physics_process(false)
	assert(player.ammo == 4 and rival.ammo == 4)
	assert(arena.pickups.size() == 3)
	player.begin_throw(Vector3(0, 6, -10))
	assert(player.ammo == 4)
	await create_timer(0.5).timeout
	assert(player.ammo == 3, "Consume once, at release")
	await create_timer(0.5).timeout
	player.begin_throw(Vector3(0, 6, -10))
	player.take_hit()
	await create_timer(0.5).timeout
	assert(player.ammo == 3, "Interrupted wind-up must not consume ammo")
	player.ammo = 0
	assert(not player.can_throw())
	await create_timer(0.4).timeout
	assert(player.can_act(), "Empty actors can still evade")
	player.empty_time = 4.9
	await create_timer(0.2).timeout
	assert(player.ammo == 1)
	await create_timer(0.3).timeout
	assert(player.ammo == 1, "Emergency gives only one charge")
	assert(player.collect_ammo(10))
	assert(player.ammo == 5)
	assert(not player.collect_ammo(2))
	var pickup = arena.pickups[1]
	player.position = pickup.position + Vector3.UP * 0.01
	await create_timer(0.1).timeout
	assert(pickup.cooldown == 0, "Full player must leave pickup intact")
	player.ammo = 2
	await create_timer(0.1).timeout
	assert(player.ammo == 4)
	assert(pickup.cooldown > 7)
	assert(pickup.display.visible)
	assert(pickup.pickup_material.albedo_color.a < 0.3)
	await create_timer(0.1).timeout
	assert(player.ammo == 4, "No repeated collection during cooldown")
	pickup.cooldown = 0.05
	await create_timer(0.1).timeout
	assert(player.ammo == 5, "Standing actor can collect after respawn, capped at five")
	# AI with low ammo must seek a live station and collect it.
	player.position = Vector3(0, 0, 15)
	rival.position = arena.pickups[0].position + Vector3(1.5, 0, 0)
	rival.ammo = 0
	rival.ai_controller.attack_timer = 100
	rival.set_physics_process(true)
	await create_timer(1.0).timeout
	assert(rival.ammo == 2, "AI must walk to and collect ammo")
	arena.finished = true
	var old_cooldown: float = pickup.cooldown
	await create_timer(0.35).timeout
	assert(pickup.cooldown == old_cooldown)
	print("PASS: starting ammo, release/cancellation, emergency, cap, pickup cooldown/respawn, AI collection, round freeze")
	arena.queue_free()
	await process_frame
	await process_frame
	print("TEST_RESULT: PASS")
	quit(0)
