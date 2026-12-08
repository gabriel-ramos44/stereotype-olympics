extends SceneTree
func _initialize():
	call_deferred("run")
func capture(file: String):
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/" + file + ".png")
func run():
	var arena = load("res://scenes/india.tscn").instantiate()
	root.add_child(arena)
	await create_timer(0.25).timeout
	arena.set_physics_process(false)
	arena.get_node("AmmoDirector").set_physics_process(false)
	arena.hud.hide()
	var a = arena.player
	var b = arena.opponent
	for actor in [a,b]:
		actor.set_physics_process(false)
		actor.face.automatic_blink = false
		actor.face.blink_timer.stop()
		actor.animator.play("Idle")
		actor.animator.advance(0.0)
		actor.animator.active = false
		actor.visual.rotation = Vector3.ZERO
	a.position = Vector3(-0.65,0,0)
	b.position = Vector3(0.65,0,0)
	var head: Vector3 = (a.skeleton.global_transform * a.skeleton.get_bone_global_pose(a.skeleton.find_bone("Head"))).origin
	print("HEAD ",head)
	arena.camera.position = Vector3(0,head.y,2.8)
	arena.camera.fov = 42
	arena.camera.look_at(Vector3(0,head.y,0))
	assert(a.face.material != b.face.material)
	assert(a.face.material.shader == b.face.material.shader)
	assert(a.face.material.get_shader_parameter("skin_texture") == b.face.material.get_shader_parameter("skin_texture"))
	for mesh in a.visual.find_children("*","MeshInstance3D",true,false):
		assert(mesh.material_override == a.face.material, "Face shader must be assigned to body")
	b.face.set_expression(1)
	await create_timer(0.05).timeout
	await capture("face-neutral-blink")
	a.face.set_expression(2)
	b.face.set_expression(0)
	await capture("face-impact-neutral")
	a.face.set_expression(0)
	a.focus_changed.emit(true)
	assert(a.face.expression == 3 and b.face.expression == 0)
	await capture("face-focused-neutral")
	a.face.blink()
	await create_timer(0.16).timeout
	assert(a.face.expression == 3, "Blink must restore focus")
	a.focus_changed.emit(false)
	a.face.blink()
	assert(a.face.expression == 1 and b.face.expression == 0)
	await create_timer(0.16).timeout
	assert(a.face.expression == 0)
	a.take_hit(true)
	assert(a.face.expression == 2)
	a.face.blink()
	assert(a.face.expression == 2, "Blink cannot interrupt impact")
	await create_timer(0.4).timeout
	assert(a.face.expression == 0)
	a.health = 1
	a.take_hit()
	await create_timer(0.4).timeout
	assert(a.face.expression == 2, "Defeated actors must not resume blinking")
	var variant: Resource = a.appearance.duplicate()
	variant.neutral_frame = variant.focused_frame
	var extra = arena.Actor.new()
	extra.arena = arena
	extra.appearance = variant
	arena.add_child(extra)
	extra.set_physics_process(false)
	extra.hide()
	assert(extra.face.material.get_shader_parameter("expression_frame") == variant.focused_frame)
	assert(b.appearance.neutral_frame == 0, "Preset changes cannot mutate shared defaults")
	assert(extra.face.material.get_shader_parameter("clean_face_texture") == b.face.material.get_shader_parameter("clean_face_texture") )
	print("PASS: independent expressions, shared assets, blink recovery, impact priority and death")
	arena.queue_free()
	await create_timer(0.2).timeout
	print("TEST_RESULT: PASS")
	quit(0)
