extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var lab = load("res://scenes/knife_step.tscn").instantiate()
	lab.participant_count = 2
	root.add_child(lab)
	var bot = lab.bots[0]
	await physics_frame
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(960, 540)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/knife-step-intro.png")
	lab.play()
	lab.set_physics_process(false)
	var p = lab.player
	var rival = lab.actors[1]
	assert(p.appearance.shirt != rival.appearance.shirt, "A duel must use two characters")
	var rig: Skeleton3D = rival.character.visual.get_node("Scene/Root/Skeleton3D")
	assert(rig.get_node("Accessory0").mesh == rival.appearance.accessories[0])
	assert(rig.get_node("Hair").mesh == rival.appearance.hair)
	assert(rig.get_node("Body").material_override == rival.character.face.material)
	# A live match must pause on focus loss and ignore attacks until resumed.
	lab.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not lab.match_hud.visible)
	assert(not lab.running and lab.panel.visible)
	right_click()
	assert(p.cut_time < 0)
	lab.play()
	right_click()
	assert(p.heavy and p.cut_time == 0 and p.windup > p.WINDUP)
	# Manual physics steps and recorded inputs must not depend on desktop focus.
	lab.set_process_unhandled_input(false)
	lab.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(lab.running)
	p.landed.connect(check_projection)
	p.restart(Vector3(0, 0, 2.4), 0)
	rival.restart(Vector3.ZERO, PI)
	assert(p.arm_pose.active and not p.arm_pose.hide_head)
	for model in [p.character.visual, p.weapon]:
		var meshes = model.find_children("*", "GeometryInstance3D", true, false)
		assert(not meshes.is_empty())
		for mesh in meshes:
			assert(mesh.is_visible_in_tree() and mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	for mesh in p.viewmodel.find_children("*", "GeometryInstance3D", true, false):
		assert(mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert(rival.character.visual.visible and rival.viewmodel == null, "Rival must keep its complete character")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/knife-step-viewmodel.png")
		rival.rotation.y += PI / 2
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/knife-step-profile.png")
		rival.rotation.y = PI
		p.look(Vector2(175, 1000))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/knife-step-viewmodel-down.png")
		p.restart(p.position, 0)
		for strong in [false, true]:
			p.request_cut(strong)
			rival.request_cut(strong)
			for frame in 17 if not strong else 27:
				p.advance(1.0 / 60, Vector2.ZERO)
				rival.advance(1.0 / 60, Vector2.ZERO)
				await physics_frame
				if p.cut_time >= p.windup and p.cut_time <= p.windup + p.sweep:
					await RenderingServer.frame_post_draw
					for fighter in [p, rival]:
						var pose := Transform3D(fighter.weapon.pivot.basis, fighter.arm_pose.attack_target)
						var blade: Transform3D = (fighter.weapon.global_transform * pose).orthonormalized()
						assert(fighter.weapon.blade_base().distance_to(blade * fighter.weapon.BLADE_ROOT) < 0.002)
						assert(fighter.weapon.blade_tip().distance_to(blade * fighter.weapon.BLADE_TIP) < 0.002)
				if frame in ([6, 10, 16] if not strong else [14, 19, 26]):
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("res://tests/knife-motion-%d.png" % frame)
			p.restart(Vector3(0, 0, 2.4), 0)
			rival.restart(Vector3.ZERO, PI)
	p.request_step(Vector2.RIGHT)
	var start: Vector3 = p.position
	p.request_cut()
	for i in 12:
		p.advance(1.0 / 60, Vector2.LEFT)
		if i == 4:
			assert(is_equal_approx(p.velocity.x, 8.0))
		await physics_frame
	assert(p.position.x > start.x + 0.8 and p.cut_time > 0, "Step must keep direction during cut")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/knife-step-viewmodel-cut.png")
	p.restart(Vector3(0, 0, 2.4), 0)
	p.request_cut()
	p.request_cut()
	for i in 41:
		if p.missed() and p.cut_time >= p.cut_end() - p.CUT_BUFFER:
			break
		p.advance(1.0 / 60, Vector2.ZERO)
		await physics_frame
	assert(p.missed() and p.cut_time > p.WINDUP + p.SWEEP + p.RECOVERY)
	assert(not p.cut_queued, "An early extra click must be discarded")
	p.request_cut()
	p.request_cut()
	for i in 55:
		p.advance(1.0 / 60, Vector2.ZERO)
		await physics_frame
		if i == 6:
			assert(p.cut_time >= 0 and p.cut_time < p.WINDUP, "Late click should start a fresh windup")
	assert(p.cut_time < 0 and rival.life == 5, "Only one follow-up and no out-of-range damage")
	assert(p.contact_left == 0 and rival.hurt_left == 0)
	# Every animation must share the same inclusive boundary and contact tick.
	for strong in [false, true]:
		var reach := 1.20 if strong else 1.35
		var contact_frame := 16 if strong else 9
		for style in 3:
			for margin in [-0.01, 0.0, 0.01]:
				p.restart(Vector3(0, 0, reach + margin), 0)
				rival.restart(Vector3.ZERO, PI)
				await physics_frame
				p.next_cut = style
				p.request_cut(strong)
				for frame in contact_frame:
					assert(rival.life == 5)
					p.advance(1.0 / 60, Vector2.ZERO)
					await physics_frame
				var damage := (2 if strong else 1) if margin <= 0 else 0
				assert(rival.life == 5 - damage, "Range or timing changed with cut style")
				p.position.z = 0.9
				for frame in 5:
					p.advance(1.0 / 60, Vector2.ZERO)
					await physics_frame
				assert(rival.life == 5 - damage, "No late hits during follow-through")
	for rear in [false, true]:
		p.restart(Vector3(0, 0, 0.95), 0)
		rival.restart(Vector3.ZERO, 0 if rear else PI)
		lab.set_process_unhandled_input(true)
		right_click()
		lab.set_process_unhandled_input(false)
		assert(lab.running and p.heavy and p.cut_time == 0 and p.windup > p.WINDUP and p.step_left == 0)
		for i in 26:
			p.advance(1.0 / 60, Vector2.ZERO)
			await physics_frame
			if not rear and p.contact_left == p.CONTACT_DURATION and DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://tests/knife-heavy-contact.png")
		assert(rival.life == (2 if rear else 3) and lab.running)
		if rear:
			while p.cut_time >= 0:
				p.advance(1.0 / 60, Vector2.ZERO)
				await physics_frame
			p.request_cut(true)
			for frame in 26:
				p.advance(1.0 / 60, Vector2.ZERO)
				await physics_frame
			assert(rival.life == 0)
	assert(lab.finished)
	assert(rival.visible and not rival.weapon.visible and rival.collision_layer == 0)
	assert(rival.character.current_clip == "Traffic Fall Forward")
	assert(rig == rival.arm_pose.get_skeleton())
	var head := rig.find_bone("Head")
	var initial_height := rig.to_global(rig.get_bone_global_pose(head).origin).y
	for frame in 33:
		await physics_frame
	assert(not lab.panel.visible and rig.to_global(rig.get_bone_global_pose(head).origin).y < initial_height - 0.5)
	if DisplayServer.get_name() != "headless":
		p.look(Vector2(0, 300))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/knife-fall.png")
	for frame in 30:
		await physics_frame
	assert(lab.panel.visible)
	# A knockout on the steep bank must lie along it, whichever way it falls.
	for yaw in [PI, PI / 2]:
		rival.restart(Vector3(11.7, 1.52, 6.6), yaw)
		assert(rival.character.quaternion.is_equal_approx(Quaternion.IDENTITY))
		rival.life = 0
		rival.fall(p)
		for frame in 80:
			await physics_frame
		assert(not rival.is_physics_processing())
		for label in ["Head", "Hips", "LeftFoot", "RightFoot"]:
			var at := rig.to_global(rig.get_bone_global_pose(rig.find_bone(label)).origin)
			var clearance: float = at.y - 2.8 * (9.0 - at.z) / 4.5
			assert(clearance > 0.05 and clearance < 0.55, "%s must rest on the ramp: %.2f" % [label, clearance])
	lab.play()
	assert(rival.weapon.visible and rival.arm_pose.active and rival.collision_layer == 4)
	assert(rival.character.quaternion.is_equal_approx(Quaternion.IDENTITY))
	p.restart(Vector3(0, 0, 1.0), 0)
	rival.restart(Vector3.ZERO, PI)
	p.request_cut()
	bot.reset()
	for i in 17:
		p.advance(1.0 / 60, Vector2.ZERO, true)
		bot.tick(rival, lab.actors, 1.0 / 60, true)
		lab.resolve_contacts()
		await physics_frame
	assert(p.clash_left > 0 and rival.clash_left > 0 and p.life == 5 and rival.life == 5)
	p.request_cut()
	assert(p.cut_time < 0 and not p.request_step(Vector2.RIGHT))
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/knife-step-clash.png")
	p.restart(Vector3(0, 0, 1.44), 0)
	rival.restart(Vector3.ZERO, PI)
	p.request_cut()
	for i in 16:
		p.advance(1.0 / 60, Vector2.ZERO, true)
		rival.advance(1.0 / 60, Vector2.ZERO, true)
		lab.resolve_contacts()
		await physics_frame
	assert(p.missed() and rival.near_left > 0 and rival.life == 5)
	p.restart(Vector3(0, 0, 2.2), 0)
	rival.restart(Vector3.ZERO, PI)
	bot.reset()
	p.request_step(Vector2.UP)
	p.request_cut()
	p.look(Vector2(500, 0))
	for i in 14:
		p.advance(1.0 / 60, Vector2.ZERO, true)
		bot.tick(rival, lab.actors, 1.0 / 60, true)
		lab.resolve_contacts()
		await physics_frame
	assert(absf(p.global_rotation.y) > 1.0)
	assert(absf(rival.position.x) > 0.85 and rival.life == 5)
	rival.restart(Vector3.ZERO, PI)
	bot.reset()
	p.restart(Vector3(0, 0, 0.88), 0)
	p.request_cut()
	for i in 6:
		p.advance(1.0 / 60, Vector2.ZERO)
		await physics_frame
	assert(p.request_step(Vector2.RIGHT))
	assert(lab.match_hud.charge == 0.0)
	for i in 16:
		p.advance(1.0 / 60, Vector2.ZERO)
		await physics_frame
	assert(p.cut_time < 0 and rival.life == 5 and not p.request_step(Vector2.LEFT))
	for trial in [
		[Vector2.UP, Vector3(0, 0, 2.55), p.Attack.THRUST, 4],
		[Vector2.UP, Vector3(1.15, 0, 2.1), p.Attack.THRUST, 5],
		[Vector2.RIGHT, Vector3(-1.2, 0, 0.95), p.Attack.CROSS, 4],
		[Vector2.LEFT, Vector3(1.2, 0, 0.95), p.Attack.CROSS, 4],
		[Vector2.DOWN, Vector3(0, 0, 0.60), p.Attack.RETREAT, 5],
	]:
		p.restart(trial[1], 0)
		rival.restart(Vector3.ZERO, PI)
		await physics_frame
		p.request_step(trial[0])
		p.request_cut()
		assert(p.attack == trial[2])
		for i in 18:
			p.advance(1.0 / 60, Vector2.ZERO)
			await physics_frame
			if p.contact_left == p.CONTACT_DURATION and DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://tests/knife-contact-%d.png" % p.attack)
		assert(rival.life == trial[3], "Unexpected contact for %s, life %d, running %s" % [trial, rival.life, lab.running])
	rival.restart(Vector3.ZERO, PI)
	p.restart(Vector3(0, 0, 0.88), 0)
	for attempt in 5:
		p.position = Vector3(0, 0, 0.88)
		p.rotation.y = 0
		for i in 40:
			p.advance(1.0 / 60, Vector2.ZERO)
			await physics_frame
		p.request_cut()
		assert(p.cut_style == attempt % 3)
		for i in 40:
			var prior_life = rival.life
			p.advance(1.0 / 60, Vector2.ZERO)
			# Audio follows wall time, so check playback on the actual hit frame.
			if rival.life < prior_life:
				assert(rival.impact_audio.playing)
			if i == 13:
				assert(p.viewmodel.position.z > 0 and rival.hurt_left > 0)
			await physics_frame
			if i == 9 and DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://tests/knife-step-windup-%d.png" % attempt)
		assert(rival.life == 4 - attempt, "Exactly one hit per cut")
	assert(lab.finished and not lab.running)
	lab.play()
	# Force a planned feint, then let the bot decide its own follow-up.
	p.restart(Vector3(0, 0, 1.05), 0)
	rival.restart(Vector3.ZERO, PI)
	rival.request_cut()
	bot.feint_planned = true
	bot.decision = 0.10
	for i in 14:
		bot.tick(rival, lab.actors, 1.0 / 60)
		await physics_frame
	assert(rival.attack == rival.Attack.CROSS and rival.step_wait > 0 and p.life == 5)
	bot.reset()
	rival.restart(Vector3.ZERO, PI)
	p.restart(Vector3(0, 0, 2.25), 0)
	p.request_cut()
	for i in 20:
		p.advance(1.0 / 60, Vector2.ZERO)
		await physics_frame
	assert(p.missed() and not p.request_step(Vector2.RIGHT))
	bot.tick(rival, lab.actors, 1.0 / 60)
	assert(rival.attack == rival.Attack.THRUST)
	for i in 550:
		bot.tick(rival, lab.actors, 1.0 / 60)
		await physics_frame
		if p.life < 5:
			break
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/knife-step-play.png")
	assert(p.life < 5, "Moving rival must hit through the shared cut action")
	assert(rival.hurt_audio.playing and rival.hurt_audio.stream != rival.impact_audio.stream)
	assert(p.camera.v_offset < 0 and not is_zero_approx(p.camera.rotation.z))
	assert(is_zero_approx(p.character.visual.rotation.x))
	assert(is_zero_approx(p.weapon.rotation.x))
	for i in 16:
		p.advance(1.0 / 60, Vector2.ZERO)
		if i == 2:
			assert(p.character.visual.rotation.x > 0)
		await physics_frame
	assert(is_zero_approx(p.camera.rotation.z) and is_zero_approx(p.camera.v_offset))
	lab.queue_free()
	await process_frame
	var arena = load("res://scenes/knife_step.tscn").instantiate()
	seed(246)
	root.add_child(arena)
	arena.set_process_unhandled_input(false)
	arena.play()
	arena.set_physics_process(false)
	await physics_frame
	assert(arena.actors.size() == 6 and arena.bots.size() == 5)
	var runner = arena.player
	# Sweep the real capsule into both ends, including the lamp at the ramp crest.
	for side in [-1,1]:
		runner.restart(Vector3(11*side,2.81,4.5),-side*PI/2)
		runner.move_and_collide(Vector3.RIGHT*side*4)
		assert(side*runner.camera.global_position.x < 13.18, "Camera entered the lantern")
		assert(side*runner.position.x > 12.7, "Lamp guard obstructs the landing")
		for x in [1.44, 3.0, 4.5]:
			runner.restart(Vector3(x,0.01,10*side),PI if side > 0 else 0.0)
			runner.move_and_collide(Vector3.BACK*side*4)
			assert(side*runner.camera.global_position.z < 12.71, "Camera entered wall trim")
			assert(side*runner.position.z > 12.35, "Ground passage blocked")
		for end in [-1,1]:
			var diagonal := Vector3(side,0,end)
			runner.restart(Vector3(12*side,0.01,11*end),atan2(-side,-end))
			runner.move_and_collide(diagonal*3)
			var eye: Vector3 = runner.camera.global_position.abs()
			assert(eye.x < 13.8 and eye.z < 12.8, "Camera entered the corner")
	runner.restart(Vector3(0, 0, 4), 0)
	runner.advance(1.0 / 60, Vector2.ZERO)
	await physics_frame
	for frame in 8:
		runner.advance(1.0 / 60, Vector2.UP)
		if frame == 0:
			assert(-runner.velocity.z > 0 and -runner.velocity.z < 5.5)
		await physics_frame
	assert(is_equal_approx(-runner.velocity.z, 5.5))
	runner.request_jump()
	for frame in 5:
		runner.advance(1.0 / 60, Vector2.ZERO)
		await physics_frame
	assert(not runner.is_on_floor() and is_equal_approx(-runner.velocity.z, 5.5))
	runner.restart(Vector3(0, 0, 4), 0)
	for frame in 3:
		runner.advance(1.0 / 60, Vector2.ZERO)
		await physics_frame
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	arena._unhandled_input(space)
	var highest := 0.0
	for frame in 48:
		if frame == 10:
			runner.request_jump()
			runner.request_cut()
		runner.advance(1.0 / 60, Vector2.UP)
		highest = maxf(highest, runner.position.y)
		if frame == 15:
			assert(runner.cut_time > 0 and not runner.is_on_floor())
		await physics_frame
	assert(highest > 1.0 and highest < 1.3 and runner.is_on_floor() and runner.position.z < 2)
	runner.restart(Vector3(-3.5, 0, 8.2), 0)
	runner.advance(1.0 / 60, Vector2.ZERO)
	await physics_frame
	runner.request_jump()
	for frame in 34:
		runner.advance(1.0 / 60, Vector2.UP)
		await physics_frame
	assert(runner.is_on_floor() and absf(runner.position.y - 0.92) < 0.04, "Jump must reach the low cargo")
	var chaser = arena.actors[1]
	chaser.restart(Vector3(-3.5, 0, 8.8), 0)
	chaser.advance(1.0 / 60, Vector2.ZERO)
	await physics_frame
	for frame in 18:
		arena.bots[0].tick(chaser, arena.actors, 1.0 / 60)
		await physics_frame
	assert(chaser.position.y > 0.92 and chaser.position.z < 7.75, "Rival must jump onto low cover: %s vs %s" % [chaser.position, runner.position])
	arena.spawn_fighter(1)
	arena.bots[0].reset()
	for side in [-1, 1]:
		for end in [-1, 1]:
			runner.restart(Vector3(side * 11.5, 0, end * 10), 0 if end > 0 else PI)
			for frame in 115:
				runner.advance(1.0 / 60, Vector2.UP)
				await physics_frame
			assert(runner.is_on_floor() and absf(runner.position.y - arena.layout.DECK) < 0.05, "Ramp must lead onto the quay")
	runner.restart(Vector3(-10.5, arena.layout.DECK, -2.5), -PI / 2)
	for frame in 180:
		runner.advance(1.0 / 60, Vector2.UP)
		await physics_frame
	assert(runner.position.x > 1 and runner.position.y > 2.7)
	runner.restart(Vector3(0, 0, 0), 0)
	for frame in 85:
		runner.advance(1.0 / 60, Vector2.UP)
		await physics_frame
	assert(runner.position.z < -4 and runner.position.y < 0.05)
	arena.spawn_fighter(0)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/knife-step-spawn.png")
		for index in range(1, 6):
			arena.actors[index].hide()
			arena.actors[index].camera.make_current()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://tests/knife-step-route-%d.png" % index)
			arena.actors[index].show()
		runner.camera.make_current()
	for actor in arena.actors:
		assert(actor.opponents.size() == 5)
		var nearest := INF
		for other in actor.opponents:
			nearest = minf(nearest, actor.position.distance_to(other.position))
		assert(nearest >= 12.0 and nearest < 12.5, "Check spacing of six-player starts")
		if actor != arena.player:
			assert(arena.routes.get_id_path(arena.bots[0].cell(actor.position), arena.bots[0].cell(arena.player.position)).size() > 1)
	for i in 5:
		arena.hit(arena.actors[1], arena.player)
	assert(arena.running and arena.overview.current and arena.player.collision_layer == 0)
	assert(arena.match_hud.visible and arena.match_hud.count == "5/6")
	assert(not arena.match_hud.hearts.visible and not arena.match_hud.meter.visible)
	assert(arena.player.visible and not arena.player.viewmodel.visible and not arena.player.arm_pose.active)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tests/knife-step-ffa.png")
	for i in 900:
		arena._physics_process(1.0 / 60)
		await physics_frame
		if arena.actors.any(func(actor): return not actor.is_player and actor.life < 5):
			break
	assert(arena.actors.any(func(actor): return not actor.is_player and actor.life < 5))
	for i in 3600:
		if arena.finished:
			break
		arena._physics_process(1.0 / 60)
		await physics_frame
	assert(arena.finished and not arena.running)
	assert(not arena.match_hud.visible)
	assert(arena.actors.filter(func(actor): return actor.life > 0).size() == 1)
	var looks: Array = arena.actors.map(func(actor): return actor.appearance)
	check_looks(arena)
	arena.play()
	check_looks(arena)
	assert(arena.player.appearance != looks[0], "A rematch must change the local look")
	assert(arena.player.camera.current and arena.actors.all(func(actor): return actor.life == 5 and actor.visible and actor.collision_layer == 4))
	assert(arena.player.viewmodel.visible and arena.player.arm_pose.active)
	assert(arena.match_hud.visible and arena.match_hud.count == "6/6")
	assert(arena.match_hud.hearts.health == 5 and arena.match_hud.charge == 1.0)
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()

func check_looks(arena: Node3D) -> void:
	var looks := {}
	var models := {}
	for actor in arena.actors:
		looks[actor.appearance] = true
		models[actor.appearance.shirt] = models.get(actor.appearance.shirt, 0) + 1
		var rig: Skeleton3D = actor.character.visual.get_node("Scene/Root/Skeleton3D")
		assert(rig.get_node("Shirt").mesh == actor.appearance.shirt and actor.arm_pose.get_skeleton() == rig)
	assert(looks.size() == 6 and models.values() == [2, 2, 2])
	assert(arena.player.viewmodel.appearance == arena.player.appearance)

func right_click() -> void:
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_RIGHT
		click.pressed = pressed
		click.position = root.get_visible_rect().get_center()
		root.push_input(click, true)

func check_projection(source: CharacterBody3D, _victim: CharacterBody3D) -> void:
	var camera: Camera3D = source.camera
	var grip: Node3D = source.viewmodel.grip
	var expected := camera.unproject_position(source.visual_contact)
	if not root.get_visible_rect().has_point(expected) or camera.is_position_behind(source.visual_contact):
		return
	var visible := camera.unproject_position(grip.to_global(source.weapon.BLADE_TIP))
	assert(expected.distance_to(visible) < 0.5, "Blade must line up with contact on screen")
