extends SceneTree
func _initialize() -> void:
	call_deferred("run")
func snapshot(file: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/" + file + ".png")
func run() -> void:
	var arena = load("res://scenes/india.tscn").instantiate()
	root.add_child(arena)
	current_scene = arena
	await create_timer(0.4).timeout
	arena.opponent.set_physics_process(false)
	var hud = arena.hud
	assert(hud.hearts.health == 3)
	assert(not hud.power.visible)
	assert(not arena.has_method("update_preview"))
	await snapshot("hud-minimal-idle")
	assert(hud.ammo_icons.ammo == 4)
	arena.player.ammo = 0
	await create_timer(0.05).timeout
	assert(hud.ammo_icons.ammo == 0 and hud.ammo_label.visible)
	await snapshot("hud-empty-ammo")
	arena.player.collect_ammo(5)
	assert(hud.ammo_icons.ammo == 5 and not hud.ammo_label.visible)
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
	assert(hud.result_title.text == "VICTORY!")
	await snapshot("hud-glass-result")
	DisplayServer.window_set_size(Vector2i(960, 540))
	await create_timer(0.3).timeout
	var viewport := root.get_visible_rect()
	for item in [hud.hearts, hud.result]:
		assert(viewport.encloses(item.get_global_rect()))
	await snapshot("hud-glass-small")
	var button: Button = hud.result.find_children("*", "Button", true, false)[0]
	button.pressed.emit()
	await create_timer(0.4).timeout
	assert(current_scene != arena)
	assert(current_scene.hud.hearts.health == 3)
	for i in range(3):
		current_scene.player.take_hit()
	await create_timer(0.3).timeout
	assert(current_scene.hud.hearts.health == 0)
	assert(current_scene.hud.result_title.text == "NICE TRY!")
	print("PASS: local hearts, contextual ribbon, no trajectory, glass results, resizing and replay")
	print("TEST_RESULT: PASS")
	quit(0)
