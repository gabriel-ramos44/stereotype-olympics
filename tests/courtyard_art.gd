extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var arena = load("res://scenes/india.tscn").instantiate()
	root.add_child(arena)
	await create_timer(0.4).timeout
	arena.set_physics_process(false)
	for actor in arena.actors:
		actor.set_physics_process(false)
	arena.get_node("AmmoDirector").set_physics_process(false)
	var art = arena.environment_builder.get_node("CourtyardArt")
	assert(art.find_children("*", "CollisionObject3D", true, false).is_empty(), "Dressing must not change gameplay collision")
	arena.hud.hide()
	arena.camera.position = Vector3(-14, 3.3, -11)
	arena.camera.look_at(Vector3(6, 2.8, 9))
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/courtyard-art.png")
	print("PASS: scenery remains separate from collision; visible objects=", Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), "; draw calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	arena.queue_free()
	await create_timer(0.2).timeout
	quit()
