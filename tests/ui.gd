extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func snapshot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/" + file + ".png")
func run() -> void:
	var arena = load("res://scenes/india.tscn").instantiate()
	arena.participant_count = 2
	arena.countdown_seconds = 0
	root.add_child(arena)
	current_scene = arena
	await create_timer(0.4).timeout
	arena.opponent.set_physics_process(false)
	var hud = arena.hud
	assert(hud.hearts.health == 3)
	assert(not hud.power.visible)
	assert(not arena.has_method("update_preview"))
	assert(hud.status.size == Vector2(128, 70))
	await snapshot("hud-minimal-idle")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	arena.charging = true
	var ammo_before: int = arena.player.ammo
	Input.parse_input_event(escape)
	await process_frame
	assert(paused and arena.match_paused and hud.sidebar.visible)
	assert(not arena.charging)
	assert(not hud.status.visible and not hud.crosshair.visible)
	var position_before: Vector3 = arena.player.position
	var empty_time_before: float = arena.player.empty_time
	await create_timer(0.2).timeout
	assert(arena.player.position == position_before and arena.player.empty_time == empty_time_before)
	await snapshot("hud-festival-pause")
	DisplayServer.window_set_size(Vector2i(960, 540))
	await create_timer(0.2).timeout
	assert(root.get_visible_rect().encloses(hud.sidebar.list.bounds()))
	await snapshot("hud-festival-pause-small")
	escape.echo = true
	Input.parse_input_event(escape)
	await process_frame
	assert(paused, "Holding Esc must not toggle pause repeatedly")
	escape.echo = false
	Input.parse_input_event(escape)
	await process_frame
	assert(not paused and not arena.match_paused)
	arena.set_match_paused(true)
	hud.sidebar.list.buttons[0].pressed.emit()
	await process_frame
	assert(not paused and not arena.match_paused and not hud.sidebar.visible)
	assert(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	assert(arena.player.ammo == ammo_before and not arena.charging)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await create_timer(0.2).timeout
	assert(hud.ammo_icons.ammo == 4)
	arena.player.ammo = 0
	arena.player.empty_time = 2.5
	await create_timer(0.05).timeout
	assert(hud.ammo_icons.ammo == 0 and hud.ammo_icons.refill >= 0.5 and hud.ammo_icons.refill < 0.7)
	await snapshot("hud-empty-ammo")
	arena.player.collect_ammo(5)
	assert(hud.ammo_icons.ammo == 5 and hud.ammo_icons.refill == 0.0)
	arena.opponent.take_hit()
	assert(hud.hearts.health == 3, "Enemy hits must not change local hearts")
	arena.player.take_hit()
	assert(hud.hearts.health == 2)
	await create_timer(0.4).timeout
	arena.charging = true
	for amount in [0.2, 0.48, 0.73, 0.98]:
		arena.charge = amount
		await create_timer(0.18).timeout
		assert(hud.power.visible)
		await snapshot("hud-ribbon-%d" % int(amount * 100))
	arena.charging = false
	await create_timer(0.25).timeout
	assert(not hud.power.visible)
	for i in range(2):
		arena.opponent.take_hit()
	await create_timer(0.3).timeout
	assert(hud.result.visible)
	assert(hud.result.title == "VICTORY!")
	assert(not hud.status.visible)
	await snapshot("hud-festival-result")
	DisplayServer.window_set_size(Vector2i(960, 540))
	await create_timer(0.3).timeout
	var viewport := root.get_visible_rect()
	for item in [hud.hearts, hud.result]:
		assert(viewport.encloses(item.get_global_rect()))
	await snapshot("hud-festival-small")
	var button: Button = hud.result.list.buttons[0]
	button.pressed.emit()
	await create_timer(0.4).timeout
	assert(current_scene != arena)
	assert(current_scene.hud.hearts.health == 3)
	assert(current_scene.actors.size() == 6, "The offline scene opens as a six-way match")
	for i in range(3):
		current_scene.player.take_hit()
	assert(not current_scene.finished, "The others play on")
	for actor in current_scene.actors.slice(1, 5):
		for i in range(3):
			actor.take_hit()
	await create_timer(0.3).timeout
	assert(current_scene.hud.hearts.health == 0)
	assert(current_scene.hud.result.title == "NICE TRY!")
	await snapshot("hud-festival-defeat")
	current_scene.hud.restart()
	await create_timer(0.4).timeout
	current_scene.set_match_paused(true)
	current_scene.hud.restart()
	await create_timer(0.4).timeout
	assert(not paused and not current_scene.match_paused)
	print("PASS: compact HUD, pause/resume, local hearts/ammo, contextual ribbon, results, resizing and replay from pause")
	print("TEST_RESULT: PASS")
	quit(0)
