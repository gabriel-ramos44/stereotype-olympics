extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func capture(label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/push-" + label + ".png")

func run() -> void:
	root.size = Vector2i(1280, 720)
	var arena = load("res://scripts/minigames/push/push_arena.gd").new()
	root.add_child(arena)
	arena.knockdown_chance = 0
	arena.vary_knockdown_time = false
	await create_timer(0.5).timeout
	assert(arena.hud.overlay.visible and not arena.hud.crosshair.visible)
	await capture("help")
	arena.start()
	arena.set_bots_enabled(false)
	await create_timer(0.3).timeout
	assert(not arena.hud.overlay.visible and arena.hud.crosshair.visible)
	var rig: Skeleton3D = arena.player.visual.find_child("Skeleton3D", true, false)
	var leg := rig.find_bone("RightUpLeg")
	var hip := rig.find_bone("Hips")
	var base := {}
	var overlay_errors: Array[String] = []
	arena.player.animator.mixer_applied.connect(func():
		base["leg"] = rig.get_bone_pose_rotation(leg)
		base["hip"] = rig.get_bone_pose_position(hip))
	arena.player.push_pose.modification_processed.connect(func():
		if not base.is_empty() and arena.player.knockdown_time <= 0:
			if absf(rig.get_bone_pose_rotation(leg).dot(base["leg"])) < 0.99999:
				overlay_errors.append("Leg was changed by the push overlay")
			if rig.get_bone_pose_position(hip).distance_to(base["hip"]) > 0.001:
				overlay_errors.append("Hip was moved by the push overlay"))
	await capture("idle")
	arena.player.position = Vector3(0, 0.02, 2)
	arena.actors[1].position = Vector3(0, 0.02, 0.85)
	await create_timer(0.1).timeout
	assert(arena.player.request_push())
	await create_timer(0.12).timeout
	assert(arena.player.current_clip == "Idle" and arena.player.push_pose.last_weight > 0.1)
	await capture("windup")
	await create_timer(0.22).timeout
	assert(arena.actors[1].stagger_time > 0 and arena.actors[1].current_clip != "Hit Chest")
	await capture("impact")
	await create_timer(0.8).timeout
	assert(arena.actors[1].current_clip == "Idle")
	# Actual window controls, not just action timers.
	Input.action_press("right")
	await create_timer(0.4).timeout
	assert(arena.player.velocity.x > 4.5)
	Input.action_release("right")
	Input.action_press("forward")
	Input.action_press("sprint")
	await create_timer(0.5).timeout
	assert(arena.player.velocity.z < -8 and arena.player.current_clip == "Sprint")
	Input.action_release("forward")
	Input.action_release("sprint")
	await create_timer(0.3).timeout
	Input.action_press("crouch")
	await create_timer(0.15).timeout
	assert(arena.player.crouching and arena.player.body_shape.shape.height < 1)
	await capture("crouch")
	Input.action_release("crouch")
	await create_timer(0.1).timeout
	arena.player.jump_buffer = 0.12
	await physics_frame
	await physics_frame
	assert(arena.player.velocity.y > 0, "Jump must leave the floor")
	await create_timer(0.8).timeout
	arena.reset_positions()
	arena.actors[1].position = Vector3(0, 0.02, 0.85)
	await create_timer(0.1).timeout
	arena.camera.set_process(false)
	arena.camera.position = Vector3(4, 2.4, 1.4)
	arena.camera.look_at(Vector3(0, 1.0, 1.4))
	arena.player.request_push()
	await create_timer(0.25).timeout
	await capture("side-contact")
	await create_timer(0.08).timeout
	await capture("side-impact")
	assert(arena.player.push_pose.last_reach < 0.85, "Procedural arm reach is bounded in world metres")
	# Same gesture while sprinting: locomotion keeps driving hips and legs.
	arena.reset_positions()
	arena.actors[1].position = Vector3(0, 0.02, 0.85)
	await create_timer(0.1).timeout
	Input.action_press("forward")
	Input.action_press("sprint")
	assert(arena.player.request_push())
	await create_timer(0.16).timeout
	assert(arena.player.current_clip in ["Sprint", "Jog Forward"])
	assert(arena.player.velocity.z < -2 and arena.player.push_pose.last_weight > 0.3)
	assert(arena.actors[1].push_pose.last_weight == 0, "One actor's arm overlay cannot leak to another")
	await capture("running-push")
	Input.action_release("forward")
	Input.action_release("sprint")
	await create_timer(0.8).timeout
	assert(arena.player.push_pose.last_weight == 0, "The gesture must blend completely out")
	assert(overlay_errors.is_empty(), str(overlay_errors))
	# A miss must still animate and reset must remove its target and pose state.
	arena.reset_positions()
	arena.actors[1].position = Vector3(6, 0.02, -5)
	await create_timer(0.1).timeout
	assert(arena.player.request_push())
	await create_timer(0.2).timeout
	assert(arena.player.push_pose.target == null and arena.player.push_pose.last_weight > 0)
	await capture("miss")
	arena.reset_positions()
	await process_frame
	assert(arena.player.push_pose.last_weight == 0 and arena.player.push_pose.target == null)
	# Force the random branch for visual verification of floor pose and get-up.
	arena.actors[1].position = Vector3(0, 0.02, 0.85)
	arena.knockdown_chance = 1
	await create_timer(0.1).timeout
	var target_rig: Skeleton3D = arena.actors[1].visual.find_child("Skeleton3D", true, false)
	var target_head := target_rig.find_bone("Head")
	var standing_head: float = target_rig.to_global(target_rig.get_bone_global_pose(target_head).origin).y
	assert(arena.player.request_push())
	await create_timer(0.58).timeout
	assert(arena.actors[1].knockdown_time > 0)
	assert(arena.actors[1].current_clip == "Push Fall Back")
	await capture("fallen")
	assert(target_rig.to_global(target_rig.get_bone_global_pose(target_head).origin).y < standing_head - 0.5, "Fall animation must actually bring the head toward the floor")
	await create_timer(0.3).timeout
	await capture("getting-up")
	await create_timer(0.5).timeout
	assert(arena.actors[1].knockdown_time == 0 and arena.actors[1].body_shape.shape.height > 1.7)
	await capture("recovered")
	# A rear push selects the forward fall and a prone-to-standing recovery.
	arena.reset_positions()
	var fallen = arena.actors[1]
	fallen.position = Vector3(0, 0.02, 0.85)
	fallen.view_yaw = 0
	fallen.visual.rotation.y = PI
	await create_timer(0.1).timeout
	assert(fallen.receive_push(arena.player, Vector3.FORWARD, true))
	assert(fallen.current_clip == "Push Fall Forward")
	await create_timer(0.3).timeout
	await capture("front-fallen")
	await create_timer(0.3).timeout
	await capture("front-getting-up")
	await create_timer(0.5).timeout
	assert(fallen.knockdown_time == 0 and fallen.current_clip == "Idle")
	assert(fallen.animator.get_animation_library("") == arena.player.animator.get_animation_library(""), "Fall clips remain shared between instances")
	# Check the rendered skeleton's fall axis, not merely the selected clip name.
	var fall_rig: Skeleton3D = fallen.visual.find_child("Skeleton3D", true, false)
	var fall_head := fall_rig.find_bone("Head")
	var fall_hips := fall_rig.find_bone("Hips")
	var measured := {"axis": Vector3.ZERO}
	fallen.push_pose.modification_processed.connect(func():
		var head_world := fall_rig.to_global(fall_rig.get_bone_global_pose(fall_head).origin)
		var hip_world := fall_rig.to_global(fall_rig.get_bone_global_pose(fall_hips).origin)
		measured["axis"] = Vector3(head_world.x - hip_world.x, 0, head_world.z - hip_world.z))
	for yaw in [0.0, 1.1]:
		for angle in [0.0, PI * 0.5, PI, -PI * 0.5, PI * 0.25]:
			arena.reset_positions()
			fallen.position = Vector3(0, 0.02, 0)
			fallen.view_yaw = yaw - PI
			fallen.visual.rotation.y = yaw
			await create_timer(0.1).timeout
			var impulse := Basis(Vector3.UP, yaw + angle) * Vector3.BACK
			assert(fallen.receive_push(arena.player, impulse, true))
			await create_timer(0.31).timeout
			var axis: Vector3 = measured["axis"]
			assert(axis.length() > 0.4 and axis.normalized().dot(impulse) > 0.95, "Rendered fall must follow world impulse, yaw=%s angle=%s axis=%s impulse=%s" % [yaw, angle, axis, impulse])
			if yaw == 0:
				await capture("direction-%d" % roundi(rad_to_deg(angle)))
			await create_timer(0.7).timeout
			assert(fallen.push_pose.fall_yaw == 0 and fallen.knockdown_time == 0)
	# Long recovery waits in a stable floor pose, then uses the same get-up clip.
	arena.reset_positions()
	fallen.position = Vector3(0, 0.02, 0)
	await create_timer(0.1).timeout
	assert(fallen.receive_push(arena.player, Vector3.RIGHT, true, 2))
	await create_timer(0.4).timeout
	await capture("long-hold-start")
	var hold_axis: Vector3 = measured["axis"]
	var hold_head := fall_rig.to_global(fall_rig.get_bone_global_pose(fall_head).origin)
	await create_timer(0.17).timeout
	await capture("long-hold-end")
	assert(hold_head.distance_to(fall_rig.to_global(fall_rig.get_bone_global_pose(fall_head).origin)) < 0.05, "Extra delay must hold the lying pose instead of stretching the fall")
	assert(hold_axis.normalized().dot(measured["axis"].normalized()) > 0.99, "Directional alignment must remain stable during the extra hold")
	await create_timer(0.4).timeout
	assert(fallen.knockdown_time > 0)
	await capture("long-getting-up")
	await create_timer(0.35).timeout
	assert(fallen.knockdown_time == 0 and fallen.push_pose.fall_yaw == 0 and fallen.current_clip == "Idle")
	arena.pause()
	root.size = Vector2i(800, 600)
	await create_timer(0.2).timeout
	await capture("small")
	var rect: Rect2 = arena.hud.ready_button.get_global_rect()
	assert(root.get_visible_rect().encloses(rect), "Help must fit the logical viewport after resizing")
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
