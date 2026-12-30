extends SceneTree
func _initialize():
	call_deferred("run")
func create_match():
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.countdown_seconds = 0
	arena.team_size = 3
	root.add_child(arena)
	for actor in arena.actors:
		actor.set_physics_process(false)
		var body = actor.skeleton.get_node("Body")
		if arena.actors.find(actor) % 2 == 1:
			assert(actor.appearance == preload("res://assets/characters/appearances/india15.res"))
		else:
			assert(actor.appearance == preload("res://assets/characters/appearances/indiawhite15.res"))
		assert(body.mesh == actor.appearance.exposed_body)
		assert(actor.skeleton.get_node("Shirt").mesh == actor.appearance.shirt)
		assert(body.material_override == actor.face.material)
		if actor != arena.player:
			assert(actor.face.material != arena.player.face.material)
	return arena
func run():
	var arena = create_match()
	await create_timer(0.3).timeout
	assert(arena.actors.size() == 6)
	assert(arena.living_actors(0).size() == 3 and arena.living_actors(1).size() == 3)
	var ally = arena.actors[1]
	var enemy = arena.actors[3]
	arena.player.position = Vector3(-4, 0.01, -12)
	ally.position = Vector3(0, 0.01, -12)
	enemy.position = Vector3(4, 0.01, -12)
	for actor in arena.actors:
		var target = arena.select_target(actor)
		assert(target != null and target.team_id != actor.team_id)
		if not actor.is_player:
			actor.ai_controller.tick(actor, 0.1)
			assert(actor.ai_controller.target_actor.team_id != actor.team_id)
	ally.receive_projectile(ally.position + Vector3.UP, arena.player)
	assert(ally.health == 3)
	arena.spawn_projectile(Vector3(-4, 1.5, -12), Vector3(24, 0, 0), arena.player)
	await create_timer(0.9).timeout
	assert(ally.health == 3 and enemy.health == 2, "Projectile must pass through ally and hit enemy")
	enemy.take_hit()
	enemy.take_hit()
	assert(not arena.finished and arena.living_actors(1).size() == 2)
	assert(arena.select_target(arena.player) != enemy)
	assert(enemy.collision_layer == 0)
	# Every living member excludes nearby supply spawning, not just duel aliases.
	var director = arena.get_node("AmmoDirector")
	director.set_physics_process(false)
	for pickup in arena.pickups:
		pickup.display.hide()
	var at: Vector3 = arena.environment_builder.get_ammo_positions()[0]
	ally.position = at
	assert(not director.safe(at, arena.pickups[0]))
	var combined: Dictionary = director.team_costs(0)
	var cell := Vector2i(floori(at.x), floori(at.z))
	var minimum := INF
	for actor in arena.living_actors(0):
		var costs: Dictionary = director.route_costs(actor.position)
		minimum = minf(minimum, costs.get(cell, INF))
	assert(combined[cell] == minimum)
	for actor in arena.living_actors(1):
		for i in range(3):
			actor.take_hit()
	assert(arena.finished)
	assert(arena.player.current_clip == "Celebration")
	assert(enemy.current_clip == "Death 01")
	arena.queue_free()
	await create_timer(0.3).timeout
	arena = create_match()
	await create_timer(0.2).timeout
	for i in range(3):
		arena.player.take_hit()
	assert(not arena.finished, "Local defeat cannot end a team round while allies live")
	assert(not arena.charging)
	await create_timer(0.05).timeout
	assert(not arena.hud.crosshair.visible)
	for actor in arena.living_actors(0):
		for i in range(3):
			actor.take_hit()
	assert(arena.finished and arena.hud.result_title.text == "NICE TRY!")
	print("PASS: 3v3 roster, hostile targets, friendly fire filtering, eliminated actors, team victory/defeat, team supply costs")
	arena.queue_free()
	await create_timer(0.2).timeout
	print("TEST_RESULT: PASS")
	quit(0)
