extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func capture(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/push-grab-" + label + ".png")

func mouse_button(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	event.position = Vector2(640, 360)
	Input.parse_input_event(event)

func run() -> void:
	root.size = Vector2i(1280, 720)
	var arena = load("res://scripts/minigames/push/push_arena.gd").new()
	root.add_child(arena)
	await create_timer(0.4).timeout
	await capture("help")
	arena.start()
	arena.set_bots_enabled(false)
	var target = arena.actors[1]
	var probe := {}
	var probe_rig: Skeleton3D = arena.player.push_pose.get_skeleton()
	arena.player.push_pose.modification_processed.connect(func():
		for side in ["Right", "Left"]:
			var shoulder := probe_rig.to_global(probe_rig.get_bone_global_pose(probe_rig.find_bone(side + "Arm")).origin)
			var elbow := probe_rig.to_global(probe_rig.get_bone_global_pose(probe_rig.find_bone(side + "ForeArm")).origin)
			var wrist := probe_rig.to_global(probe_rig.get_bone_global_pose(probe_rig.find_bone(side + "Hand")).origin)
			var knuckle := probe_rig.to_global(probe_rig.get_bone_global_pose(probe_rig.find_bone(side + "HandIndex1")).origin)
			var palm := wrist.lerp(knuckle, 0.5)
			var contact: Vector3 = arena.player.grab.contact_point(target, -1.0 if side == "Right" else 1.0)
			probe[side] = [shoulder, wrist, shoulder.distance_to(elbow) + elbow.distance_to(wrist), palm.distance_to(contact)])
	target.position = Vector3(0, 0.02, 1.23)
	await create_timer(0.1).timeout
	arena.camera.set_process(false)
	arena.camera.position = Vector3(3.4, 2.2, 2.9)
	arena.camera.look_at(Vector3(0, 1.1, 1.4))
	mouse_button(true)
	await create_timer(0.3).timeout
	assert(arena.player.grab.target == target and target.grab.holder == arena.player, "Mouse press must create a real hold")
	assert(arena.player.push_pose.last_weight > 0.95, "Hold gesture weight: %s clip: %s" % [arena.player.push_pose.last_weight, arena.player.current_clip])
	await capture("holding")
	for side in ["Right", "Left"]:
		assert(probe[side][3] < 0.025, "Palm must touch the torso contact point: %s gap=%s" % [side, probe[side][3]])
		assert(absf(probe[side][2] - 0.47904) < 0.001, "The arm cannot stretch to fake contact")
	mouse_button(false)
	await create_timer(0.25).timeout
	assert(not arena.player.grab.busy() and not target.grab.busy() and arena.player.push_pose.last_weight == 0)
	await capture("released")
	arena.reset_positions()
	target.position = Vector3(0, 0.02, 1.23)
	target.view_yaw = 0
	target.visual.rotation.y = PI
	arena.bots[0].set_physics_process(false)
	await create_timer(0.1).timeout
	mouse_button(true)
	await create_timer(0.25).timeout
	target.move_input = Vector2(0, -1)
	Input.action_press("forward")
	Input.action_press("sprint")
	await create_timer(0.16).timeout
	assert(arena.player.grab.is_holding(), "Grip persists while both runners move together")
	assert(arena.player.velocity.z < -0.5 and not arena.player.sprinting and not target.sprinting, "Moving contact: velocity=%s sprint=%s victim_sprint=%s positions=%s / %s" % [arena.player.velocity, arena.player.sprinting, target.sprinting, arena.player.position, target.position])
	await capture("moving")
	for side in ["Right", "Left"]:
		assert(probe[side][3] < 0.035, "Moving palm remains on the torso: %s gap=%s" % [side, probe[side][3]])
	Input.action_release("forward")
	Input.action_release("sprint")
	target.move_input = Vector2.ZERO
	# Check front, rear and side contact while the locomotion changes torso pose.
	for yaw in [0.0, PI, PI * 0.5]:
		arena.reset_positions()
		await create_timer(0.1).timeout
		target.position = Vector3(0, 0.02, 1.23)
		target.view_yaw = yaw - PI
		target.visual.rotation.y = yaw
		await create_timer(0.1).timeout
		assert(arena.player.grab.request())
		await create_timer(0.4).timeout
		assert(arena.player.grab.is_holding(), "Contact scenario must establish a grip: source=%s target=%s cooldown=%s" % [arena.player.position, target.position, target.grab.protection])
		await capture("contact-%d" % roundi(rad_to_deg(yaw)))
		for side in ["Right", "Left"]:
			assert(probe[side][3] < 0.035, "Both palms contact the skin from every side: yaw=%s hand=%s gap=%s" % [yaw, side, probe[side][3]])
	arena.pause()
	assert(not arena.player.grab.busy() and not target.grab.busy())
	root.size = Vector2i(800, 600)
	await create_timer(0.2).timeout
	await capture("small")
	assert(root.get_visible_rect().encloses(arena.hud.ready_button.get_global_rect()))
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()

