extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func snapshot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	assert(not frame.is_empty())
	assert(frame.save_png("res://tests/subway-" + name + ".png") == OK)

func inspect_passenger(arena: Node3D) -> void:
	var presentation = arena.passenger.presentation
	presentation.set_process(false)
	for actor in arena.actors:
		actor.hide()
	arena.hud.hide()
	var focus: Vector3 = arena.passenger.position + Vector3(0, 0.85, 0)
	arena.camera.size = 2.2
	arena.camera.position = focus + Vector3(2.3, 1.3, 2.9)
	arena.camera.look_at(focus)
	var heights: Array[float] = []
	var clock: float = arena.passenger.remaining
	for profile in range(presentation.Reading.PROFILES.size()):
		presentation.select_reading_profile(profile)
		await create_timer(0.35).timeout
		assert(presentation.phone.visible)
		var rig: Skeleton3D = presentation.skeleton
		var head := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin)
		var phone: MeshInstance3D = presentation.phone_body
		var eyes := head + Vector3.UP * 0.1
		assert(phone.global_position.distance_to(head) > 0.30, "Reading phone must stay clear of the head")
		assert(phone.global_position.y < head.y, "Reading profiles must not cover the face")
		assert((-phone.global_basis.z).normalized().dot((eyes - phone.global_position).normalized()) > 0.65, "The tilted screen must face the reader")
		var gaze := (rig.global_basis * rig.get_bone_global_pose(rig.find_bone("Head")).basis.z).normalized()
		assert(gaze.dot((phone.global_position - eyes).normalized()) > 0.95, "The passenger must look down toward the screen")
		for hand in ["RightHand", "LeftHand"]:
			var wrist := rig.to_global(rig.get_bone_global_pose(rig.find_bone(hand)).origin)
			assert(wrist.distance_to(phone.global_position) < 0.19)
		heights.append(phone.global_position.y)
		await snapshot("passenger-reading-%d" % profile)
	assert(heights.max() - heights.min() > 0.12, "Reading poses must vary the phone height visibly")
	assert(arena.passenger.remaining == clock, "Visual variation cannot advance the attention clock")
	presentation.set_process(true)
	for actor in arena.actors:
		actor.show()
	arena.hud.show()
	arena.camera.frame_slot(arena.local_slot)

func inspect_focus_release() -> void:
	var arena = load("res://scenes/japan_subway.tscn").instantiate()
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.start_round()
	arena.advance(3.0)
	arena.bots.clear()
	arena.passenger.remaining = 20.0
	var input := InputEventMouseButton.new()
	input.button_index = MOUSE_BUTTON_LEFT
	input.pressed = true
	arena._unhandled_input(input)
	arena.advance(0.5)
	await snapshot("focus-approaching")
	arena.scenery.poster_rng.seed = 905
	var found_rare := false
	for index in range(200):
		if arena.scenery.roll_route_poster():
			found_rare = true
			break
	assert(found_rare)
	await snapshot("rare-poster")
	var ring = arena.hud.focus_ring
	assert(ring.visible)
	assert(ring.focus_bounds.has_point(arena.camera.unproject_position(arena.passenger.presentation.face_position())))
	assert(ring.focus_bounds.has_point(arena.camera.unproject_position(arena.passenger.global_position)))
	arena.advance(1.0)
	assert(arena.player.in_focus() and arena.player.photos == 0)
	await snapshot("focus-aligned-small")
	input.pressed = false
	arena._unhandled_input(input)
	assert(arena.hud.feedback_audio.playing and arena.hud.feedback_audio.stream == arena.hud.SHUTTER_SOUND)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(arena.player.photos == 1 and ring.visible and ring.feedback_success)
	await snapshot("focus-success-feedback")
	await create_timer(0.6).timeout
	assert(not ring.visible and not arena.hud.feedback_audio.playing)
	# Other contestants cannot trigger the local player's sound or indicator.
	var bot = arena.actors[1]
	bot.request_capture(true)
	bot.tick(bot.capture_time, false)
	bot.request_capture(false)
	assert(bot.presentation.photo_flash != null and bot.presentation.photo_flash.visible, "A successful photo must flash at the phone")
	await snapshot("photo-flash")
	assert(not arena.hud.feedback_audio.playing and not ring.visible)
	input.pressed = true
	arena._unhandled_input(input)
	arena.advance(1.8)
	await snapshot("focus-too-late")
	input.pressed = false
	arena._unhandled_input(input)
	assert(arena.player.photos == 1 and not ring.feedback_success and ring.feedback_left > 0.0)
	assert(arena.hud.feedback_audio.playing and arena.hud.feedback_audio.stream == arena.hud.ERROR_SOUND)
	await snapshot("focus-error-feedback")
	input.pressed = true
	arena._unhandled_input(input)
	assert(ring.feedback_left == 0.0 and not arena.hud.feedback_audio.playing, "A new attempt cancels the previous response without a cooldown")
	arena.advance(1.5)
	arena._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(arena.player.photos == 1 and not arena.player.raised and not arena.hud.feedback_audio.playing)
	input.pressed = false
	arena._unhandled_input(input)
	input.pressed = true
	arena._unhandled_input(input)
	arena.advance(0.2)
	input.pressed = false
	arena._unhandled_input(input)
	assert(arena.hud.feedback_audio.playing and ring.feedback_left > 0.0)
	arena.start_round()
	arena.advance(3.0)
	assert(not arena.hud.feedback_audio.playing and ring.feedback_left == 0.0 and not ring.visible)
	arena.queue_free()
	await process_frame

func inspect_turns(arena: Node3D) -> void:
	var reader = arena.passenger.presentation
	reader.set_process(false)
	for actor in arena.actors:
		actor.hide()
	arena.hud.hide()
	var focus: Vector3 = arena.passenger.position + Vector3(0, 0.75, 0)
	arena.camera.size = 2.5
	arena.camera.position = focus + Vector3(2.3, 1.6, 3.0)
	arena.camera.look_at(focus)
	for direction in [-1.0, 1.0]:
		reader.rotation.y = 0.0
		reader.begin_scan_turn(direction * 1.1, arena.passenger.warning_duration)
		reader.animator.stop()
		reader.animator.play(reader.turn_clip, 0.0)
		var previous := 0.0
		for fraction in [0.0, 0.35, 0.75]:
			reader.advance_turn((fraction - previous) * reader.turn_duration)
			previous = fraction
			reader.animator.seek(reader.animator.get_animation(reader.turn_clip).length * fraction, true)
			reader.animator.advance(0.0)
			reader.animator.pause()
			await snapshot("passenger-turn-%d-%d" % [int(direction), int(fraction * 100)])
		reader.finish_turn()
	for idle in range(reader.Reading.WATCH_IDLES.size()):
		reader.play("PassengerWatch%d" % idle)
		reader.animator.stop()
		reader.animator.play(reader.active_clip, 0.0)
		reader.animator.seek(0.9, true)
		reader.animator.advance(0.0)
		reader.animator.pause()
		await snapshot("passenger-watch-idle-%d" % idle)
	reader.begin_reading(arena.passenger.warning_duration)
	reader.play(reader.posture_clip("Capture", "PhoneHold"))
	reader.animator.stop()
	reader.animator.play(reader.active_clip, 0.0)
	reader.advance_turn(reader.turn_duration * 0.5)
	reader.animator.seek(0.4, true)
	reader.animator.advance(0.0)
	reader.animator.pause()
	await snapshot("passenger-reading-return")
	reader.advance_turn(reader.turn_duration)
	reader.animator.play(reader.posture_clip("Capture", "PhoneHold"))
	reader.set_process(true)
	for actor in arena.actors:
		actor.show()
	arena.hud.show()
	arena.camera.frame_slot(arena.local_slot)

func inspect_pepper_spray() -> void:
	var arena = load("res://scenes/japan_subway.tscn").instantiate()
	arena.participant_count = 3
	arena.distraction_seed = 6351
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.start_round()
	arena.advance(3.0)
	arena.bots.clear()
	var effects = arena.pepper_effects
	effects.set_process(false)
	var reader = arena.passenger.presentation
	reader.set_process(false)
	arena.passenger.phase = arena.Passenger.Phase.WATCHING
	var input := InputEventMouseButton.new()
	input.button_index = MOUSE_BUTTON_LEFT
	input.pressed = true
	arena._unhandled_input(input)
	assert(arena.player.eliminated and not arena.finished)
	effects.advance(effects.AIM_TIME + 0.01)
	await create_timer(0.25).timeout
	effects.advance(effects.RAISE_TIME + 0.04)
	assert(effects.burst != null and reader.pepper_mount.visible)
	assert(effects.spray_audio.playing and effects.SPRAY_SOUNDS.has(effects.spray_audio.stream))
	effects.advance(0.06)
	effects.advance(0.07)
	assert(effects.burst.face_material.get_shader_parameter("age") > effects.burst.TRAVEL_TIME)
	assert(arena.hud.alert.visible and arena.hud.sweat.visible)
	await snapshot("pepper-spray-gameplay")
	# Freeze presentation and toggle only the effect to verify actual shader output.
	arena.process_mode = Node.PROCESS_MODE_DISABLED
	effects.burst.hide()
	await process_frame
	await RenderingServer.frame_post_draw
	var before_smoke := root.get_texture().get_image()
	effects.burst.show()
	await process_frame
	await RenderingServer.frame_post_draw
	var after_smoke := root.get_texture().get_image()
	arena.process_mode = Node.PROCESS_MODE_INHERIT
	var changed_pixels := 0
	for y in after_smoke.get_height():
		for x in after_smoke.get_width():
			var before := before_smoke.get_pixel(x, y)
			var after := after_smoke.get_pixel(x, y)
			if absf(before.r - after.r) + absf(before.g - after.g) + absf(before.b - after.b) > 0.04:
				changed_pixels += 1
	assert(changed_pixels > 8, "The supplied smoke shader must visibly render between nozzle and face")
	arena.hud.hide()
	arena.actors[2].hide()
	var focus: Vector3 = (arena.passenger.position + arena.player.position) * 0.5 + Vector3.UP * 0.8
	arena.camera.size = 4.4
	arena.camera.position = focus + Vector3(2.8, 3.4, 5.0)
	arena.camera.look_at(focus)
	effects.advance(0.0)
	await snapshot("pepper-spray-close")
	effects.advance(effects.BURST_TIME + 0.05 - effects.burst.age)
	assert(effects.burst.age < effects.BURST_TIME + effects.burst.TAIL_TIME, "Mist must linger after emission stops")
	await snapshot("pepper-spray-mist")
	assert(arena.player.presentation.fainted)
	await create_timer(0.6).timeout
	await snapshot("pepper-spray-fainted")
	arena.actors[1].request_capture(true)
	arena.actors[1].tick(0.0, true)
	assert(effects.pending.size() == 1)
	effects.advance(effects.TOTAL_TIME)
	effects.advance(effects.AIM_TIME + 0.01)
	await create_timer(0.25).timeout
	effects.advance(effects.RAISE_TIME + 0.04)
	assert(effects.active_target == arena.actors[1] and effects.burst != null)
	await snapshot("pepper-spray-bot")
	arena.start_round()
	arena.advance(3.0)
	assert(effects.active_target == null and effects.burst == null and not reader.pepper_mount.visible)
	assert(not arena.player.eliminated and not arena.actors[1].eliminated)
	await process_frame
	arena.queue_free()
	await process_frame

func check_indoor_materials(arena: Node3D) -> void:
	var shared := {}
	var occupants: Array = []
	occupants.append_array(arena.actors)
	occupants.append(arena.passenger)
	for actor in occupants:
		var p = actor.presentation
		var look = p.appearance
		const ModularLook = preload("res://scripts/characters/base15_appearance.gd")
		if look is ModularLook:
			assert(p.skeleton.get_node("Body").material_override==p.face_material)
			for label in look.parts():
				var piece = p.skeleton.get_node(label)
				# Donor hands share the body material, so face and hands receive the same light.
				var expected = p.face_material if label=="Limbs" else look.part_materials.get(label)
				assert(piece.mesh==look.parts()[label] and piece.material_override==expected)
			continue
		assert(look.portrait_outfit_mesh and look.portrait_outfit_detail)
		assert(p.face_material.get_shader_parameter("indoor") == true)
		assert(p.face_material.get_shader_parameter("outfit_detail") == look.portrait_outfit_detail)
		var parts := 0
		for item in p.visual.find_children("*", "MeshInstance3D", true, false):
			if item.mesh == look.portrait_outfit_mesh:
				assert(item.material_override == p.face_material)
				parts += 1
			elif item.mesh in [look.portrait_hair, look.portrait_footwear]:
				var original = item.mesh.surface_get_material(0)
				assert(original.get_shader_parameter("indoor") != true)
				assert(item.material_override.get_shader_parameter("indoor") == true)
				assert(shared.get(original,item.material_override) == item.material_override)
				shared[original] = item.material_override
				parts += 1
		assert(parts == 3)


func run() -> void:
	var arena = load("res://scenes/japan_subway.tscn").instantiate()
	arena.distraction_seed = 6351
	root.add_child(arena)
	arena.set_physics_process(false)
	await create_timer(0.3).timeout
	assert(arena.briefing.is_open() and not arena.started)
	check_indoor_materials(arena)
	var ambience: AudioStreamPlayer = arena.get_node("CarriageAmbience")
	assert(not ambience.playing and ambience.stream.loop)
	await snapshot("intro")
	arena.briefing.button.pressed.emit()
	var before_scan: float = arena.passenger.remaining
	assert(not arena.started and not arena.round_chime.playing and arena.hud.countdown.visible)
	assert(arena.hud.tick.playing and arena.hud.tick.pitch_scale == 1.0)
	arena.advance(0.5)
	await snapshot("countdown")
	arena.left_pressed = true
	arena.update_local_capture()
	arena.left_pressed = false
	arena.advance(0.5)
	assert(arena.hud.tick.playing and arena.hud.tick.pitch_scale > 1.0)
	arena.advance(1.0)
	assert(arena.hud.tick.playing and arena.hud.tick.pitch_scale > 1.1)
	arena.advance(.99)
	assert(not ambience.playing)
	assert(not arena.player.raised and not arena.round_chime.playing and not arena.started)
	assert(arena.passenger.remaining == before_scan and arena.time_left == arena.round_duration)
	arena.advance(0.01)
	assert(arena.round_chime.playing and not arena.hud.tick.playing and arena.hud.countdown.visible)
	assert(not ambience.playing)
	await create_timer(.16).timeout
	await snapshot("go")
	await create_timer(.5).timeout
	assert(not arena.hud.countdown.visible)
	if arena.round_chime.playing:
		await arena.round_chime.finished
	assert(ambience.playing)
	ambience.seek(ambience.stream.get_length()-0.12)
	await create_timer(0.35).timeout
	assert(ambience.playing and ambience.get_playback_position() < 1.0)
	assert(arena.started and not arena.briefing.is_open())
	assert(arena.hud.clock_panel.visible and arena.hud.clock_label.text == "0:45")
	arena.bots.clear()
	await create_timer(0.25).timeout
	check_indoor_materials(arena)
	await snapshot("idle-six")
	await inspect_passenger(arena)
	await inspect_turns(arena)
	for actor in arena.actors:
		actor.request_capture(true)
		actor.tick(0.65, false)
	await create_timer(0.45).timeout
	for actor in arena.actors:
		assert(actor.raised and actor.presentation.phone.visible)
		assert(actor.presentation.active_clip == actor.presentation.posture_clip("Capture", ""))
		var presentation = actor.presentation
		var phone: MeshInstance3D = presentation.phone_body
		assert(phone.global_basis.y.normalized().dot(Vector3.UP) > 0.98, "The phone must be held in portrait orientation")
		var direction: Vector3 = arena.passenger.global_position - phone.global_position
		direction.y = 0.0
		assert(phone.global_basis.z.normalized().dot(direction.normalized()) > 0.93, "The back camera must face the passenger")
		var rig: Skeleton3D = presentation.skeleton
		var head := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin)
		var clearance := (phone.global_position - head).dot(phone.global_basis.z.normalized())
		assert(clearance > 0.30, "The camera must be held in front of the face with head clearance")
		for hand in ["RightHand", "LeftHand"]:
			var skeleton: Skeleton3D = presentation.skeleton
			var wrist := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(hand)).origin)
			assert(wrist.distance_to(phone.global_position) < 0.19, "Both hands must grip the same phone")
	await snapshot("all-seated-capture")
	# Inspect the grip at a useful scale, beyond the gameplay camera's silhouette.
	var close_actor = arena.actors[4]
	for actor in arena.actors:
		actor.visible = actor == close_actor
	arena.passenger.hide()
	arena.hud.hide()
	var focus: Vector3 = close_actor.position + Vector3(0, 0.74, 0)
	arena.camera.size = 2.1
	arena.camera.position = focus + Vector3(-2.8, 1.4, -0.3)
	arena.camera.look_at(focus)
	await snapshot("phone-grip-close")
	arena.camera.position = focus + Vector3(-0.3, 1.1, 3.0)
	arena.camera.look_at(focus)
	await snapshot("phone-reach-profile")
	# Both bench orientations and all six seated variants need a close inspection.
	var grip_sheet := Image.create(1920, 1440, false, Image.FORMAT_RGB8)
	for slot in range(arena.actors.size()):
		var subject = arena.actors[slot]
		for actor in arena.actors:
			actor.visible = actor == subject
		var grip_focus: Vector3 = subject.presentation.phone_body.global_position
		var grip_basis: Basis = subject.presentation.phone_body.global_basis.orthonormalized()
		arena.camera.size = 1.4
		for view in range(2):
			var axis: Vector3 = grip_basis.z if view == 0 else grip_basis.x
			if view == 1 and slot == 5:
				axis = -axis # Inspect from the aisle rather than behind the end wall.
			arena.camera.position = grip_focus + axis * 2.8 + Vector3.UP * 0.9
			arena.camera.look_at(grip_focus)
			await snapshot("phone-grip-slot-%d-view-%d" % [slot, view])
			var thumb := root.get_texture().get_image()
			thumb.convert(Image.FORMAT_RGB8)
			thumb.resize(640, 360, Image.INTERPOLATE_BILINEAR)
			grip_sheet.blit_rect(thumb, Rect2i(0, 0, 640, 360), Vector2i((slot % 3) * 640, (slot / 3 * 2 + view) * 360))
	assert(grip_sheet.save_png("res://tests/subway-phone-grips-six.png") == OK)
	for actor in arena.actors:
		actor.show()
	arena.passenger.show()
	arena.hud.show()
	arena.camera.frame_slot(arena.local_slot)
	for actor in arena.actors:
		actor.request_capture(false)
	await create_timer(0.4).timeout
	for actor in arena.actors:
		assert(not actor.presentation.phone.visible and actor.presentation.active_clip == actor.presentation.posture_clip("Idle", ""), "Lowering must return the device to the lap and hide it")
		var rig: Skeleton3D = actor.presentation.skeleton
		for hand in ["RightHand", "LeftHand"]:
			for joint in ["Index1", "Index2", "Index3"]:
				var bone := rig.find_bone(hand + joint)
				assert(bone >= 0)
				var rest := rig.get_bone_rest(bone).basis.get_rotation_quaternion()
				assert(rest.angle_to(rig.get_bone_pose_rotation(bone)) < 0.36, "Lowering the phone must leave the fingers relaxed")
	await snapshot("phones-lowered")
	var input := InputEventMouseButton.new()
	input.button_index = MOUSE_BUTTON_LEFT
	input.pressed = true
	arena._unhandled_input(input)
	arena.advance(0.65)
	await create_timer(0.25).timeout
	assert(arena.player.raised and arena.player.presentation.phone.visible)
	assert(arena.hud.focus_ring.visible)
	await snapshot("capture")
	input.pressed = false
	arena._unhandled_input(input)
	assert(not arena.player.raised and arena.player.progress == 0.0)
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	arena._unhandled_input(key)
	input.pressed = true
	arena._unhandled_input(input)
	input.pressed = false
	arena._unhandled_input(input)
	assert(arena.player.requested, "Releasing mouse must preserve held Space")
	arena._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not arena.player.requested and not arena.space_pressed)
	# Holding a partial capture into a scan is caught at the transition.
	input.pressed = true
	arena._unhandled_input(input)
	arena.advance(0.2)
	arena.passenger.remaining = arena.passenger.cue_duration + 0.05
	arena.advance(0.1)
	assert(arena.passenger.warning_active and arena.passenger.phase == arena.Passenger.Phase.PHONE)
	var cue_time: float = arena.passenger.remaining
	var reader = arena.passenger.presentation
	assert(is_equal_approx(reader.animator.get_animation(reader.active_clip).length / reader.animator.speed_scale, cue_time), "Cue playback must fit the sampled time left")
	assert(not arena.player.eliminated and arena.player.raised)
	await create_timer(0.3).timeout
	assert(arena.passenger.presentation.active_clip == arena.passenger.presentation.posture_clip("Cue", ""))
	await snapshot("distraction-ending")
	arena.advance(arena.passenger.remaining)
	assert(arena.passenger.phase == arena.Passenger.Phase.TURNING)
	assert(arena.passenger.presentation.turn_active)
	assert(is_equal_approx(arena.passenger.presentation.animator.get_animation(arena.passenger.presentation.active_clip).length / arena.passenger.presentation.animator.speed_scale, arena.pepper_effects.AIM_TIME), "A caught contestant triggers the spray reaction's aiming step")
	assert(arena.player.eliminated and arena.player.stopped and arena.player.progress == 0.0)
	assert(not arena.player.presentation.phone.visible)
	input.pressed = false
	arena._unhandled_input(input)
	arena.advance(0.4)
	await create_timer(0.2).timeout
	await snapshot("warning")
	arena.advance(0.45)
	# A caught local player cannot retry while the others finish their round.
	input.pressed = true
	arena._unhandled_input(input)
	assert(arena.player.eliminated and not arena.player.raised and not arena.player.requested)
	assert(not arena.finished and arena.hud.route.board.is_visible_in_tree())
	arena.advance(0.05)
	assert(arena.player.eliminated and not arena.player.presentation.phone.visible)
	await create_timer(0.15).timeout
	assert(arena.hud.route.totals[arena.player.slot] == arena.player.photos)
	await snapshot("caught")
	arena.start_round()
	arena.advance(3.0)
	for photo in range(4):
		arena.player.request_capture(false)
		arena.player.request_capture(true)
		arena.player.tick(1.5, false)
		arena.player.request_capture(false)
	assert(arena.player.photos == 4)
	arena.check_round_end()
	assert(not arena.finished, "Four photos cannot end a timed round")
	arena.time_left = 0.05
	arena.passenger.remaining = 1.0
	arena.advance(0.06)
	assert(arena.hud.result.visible and arena.hud.result.title == "YOU WIN!")
	await create_timer(0.25).timeout
	await snapshot("result")
	DisplayServer.window_set_size(Vector2i(960, 540))
	await create_timer(0.3).timeout
	assert(root.get_visible_rect().encloses(arena.hud.result.list.bounds()))
	assert(root.get_visible_rect().encloses(arena.hud.result.list.buttons[0].get_global_rect()))
	await snapshot("result-small")
	arena.hud.result.list.buttons[0].pressed.emit()
	assert(not ambience.playing)
	arena.advance(3.0)
	assert(arena.round_chime.playing and not ambience.playing)
	await arena.round_chime.finished
	assert(not arena.finished and not arena.player.raised and arena.player.photos == 0)
	assert(not arena.player.eliminated and arena.hud.clock_label.text == "0:45")
	await create_timer(0.3).timeout
	assert(ambience.playing and not arena.hud.alert.visible and not arena.hud.sweat.visible)
	await snapshot("sitting-replay")
	arena.start_round()
	arena.advance(3.0)
	await create_timer(0.3).timeout
	await snapshot("sitting-next-replay")
	arena.queue_free()
	await process_frame
	arena = load("res://scenes/japan_subway.tscn").instantiate()
	arena.distraction_seed = 6351
	arena.participant_count = 5
	arena.local_slot = 4
	root.add_child(arena)
	arena.set_physics_process(false)
	await create_timer(0.5).timeout # The panel slides in.
	assert(root.get_visible_rect().encloses(arena.briefing.button.get_global_rect()))
	await snapshot("intro-small")
	arena.start_round()
	arena.advance(3.0)
	await create_timer(0.25).timeout
	assert(root.get_visible_rect().encloses(arena.hud.clock_panel.get_global_rect()))
	assert(root.get_visible_rect().encloses(arena.hud.route.board.get_global_rect()))
	assert(arena.hud.route.mirrored and arena.hud.route.totals.size() == 5)
	var route = arena.hud.route
	route.set_names({4:"MaximilianAlexander12345",0:"Ana",2:"João Silva"})
	await snapshot("online-names-small")
	assert(root.get_visible_rect().encloses(route.board.get_global_rect()))
	assert(route.name_labels[0].text=="Ana" and route.name_labels[1].text=="Bot 2")
	var nickname: Label = route.name_labels[4]
	assert(nickname.clip_text and nickname.get_line_count()==1)
	assert(nickname.text_overrun_behavior==TextServer.OVERRUN_TRIM_ELLIPSIS_FORCE)
	assert(nickname.position.x+nickname.size.x<=route.card_width-58)
	assert(arena.actors.size() == 5 and arena.player.slot == 4)
	for actor in arena.actors:
		assert(root.get_visible_rect().has_point(arena.camera.unproject_position(actor.global_position + Vector3.UP)), "Every participant must remain in the local view")
	await snapshot("five-opposite-view")
	arena.passenger.phase = arena.Passenger.Phase.WATCHING
	input.pressed = true
	arena._unhandled_input(input)
	assert(arena.player.eliminated and not arena.finished)
	await snapshot("caught-small")
	arena.time_left = 0.01
	arena.advance(0.02)
	assert(arena.hud.result.title == "CAUGHT!")
	assert(root.get_visible_rect().encloses(arena.hud.result.list.bounds()))
	await snapshot("caught-result-small")
	arena.queue_free()
	await process_frame
	# Solo capture ends immediately on a flagrant and only replay restores eligibility.
	arena = load("res://scenes/japan_subway.tscn").instantiate()
	arena.participant_count = 1
	arena.distraction_seed = 6351
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.start_round()
	arena.advance(3.0)
	arena.passenger.phase = arena.Passenger.Phase.WATCHING
	input.pressed = true
	arena._unhandled_input(input)
	assert(arena.finished and arena.player.eliminated)
	assert(arena.hud.result.title == "CAUGHT!" and not arena.hud.clock_panel.visible)
	await snapshot("solo-caught-result")
	arena.hud.result.list.buttons[0].pressed.emit()
	arena.advance(3.0)
	assert(not arena.player.eliminated and not arena.finished)
	assert(arena.hud.clock_panel.visible and arena.hud.clock_label.text == "0:45")
	arena.time_left = 0.01
	arena.advance(0.02)
	assert(arena.hud.result.title == "TIME'S UP!" and not arena.player.eliminated)
	await snapshot("solo-time-up")
	arena.queue_free()
	await process_frame
	await inspect_pepper_spray()
	await inspect_focus_release()
	# Allow the mixer to retire the last scene playback before shutting down.
	await create_timer(0.35).timeout
	assert(not is_instance_valid(ambience))
	print("PASS: subway rendered intro, local phone/input, capture, warning, caught, result, replay and small five-player view")
	print("TEST_RESULT: PASS")
	quit(0)
