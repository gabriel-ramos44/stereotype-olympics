extends SceneTree

const Scene = preload("res://scenes/japan_subway.tscn")
const Participant = preload("res://scripts/minigames/japan_subway/subway_participant.gd")
const Passenger = preload("res://scripts/minigames/japan_subway/subway_passenger.gd")
const Character = preload("res://scripts/minigames/japan_subway/subway_character.gd")

func _initialize() -> void:
	call_deferred("run")

func make_match(count: int, team_size := 1, local_slot := 0):
	var arena = Scene.instantiate()
	arena.distraction_seed = 6351
	arena.participant_count = count
	arena.team_size = team_size
	arena.local_slot = local_slot
	root.add_child(arena)
	arena.set_physics_process(false)
	arena.start_round()
	arena.advance(3.0)
	return arena

func assert_seated(presentation: Node3D) -> void:
	presentation.animator.advance(0.0)
	var skeleton: Skeleton3D = presentation.skeleton
	var hips := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin)
	assert(absf(hips.y - 0.4) < 0.02, "Pelvis must stay on the cushion in every seated action")
	for name in ["LeftFoot", "RightFoot"]:
		var foot := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(name)).origin)
		assert(foot.y < hips.y and foot.y > 0.04)
		assert(absf(foot.x) < 3.04, "Feet must extend beyond the front of the bench instead of through it")

func assert_seated_actions(presentation: Node3D) -> void:
	assert(not presentation.animator.has_animation("Pistol Idle"))
	var raise_clip: String = presentation.posture_clip("Raise", "")
	presentation.animator.play(raise_clip, 0.0)
	presentation.animator.seek(0.0, true)
	presentation.animator.advance(0.0)
	var hand_bone: int = presentation.skeleton.find_bone("RightHand")
	var lowered_hand: Vector3 = presentation.skeleton.get_bone_global_pose(hand_bone).origin
	presentation.animator.seek(presentation.animator.get_animation(raise_clip).length, true)
	presentation.animator.advance(0.0)
	var raised_hand: Vector3 = presentation.skeleton.get_bone_global_pose(hand_bone).origin
	assert(raised_hand.distance_to(lowered_hand) > 0.04, "The authored raise clip must actually move the hand: %s / %f" % [raise_clip, raised_hand.distance_to(lowered_hand)])
	for state in ["Idle", "Raise", "Capture", "Lower", "React", "Celebrate"]:
		presentation.animator.play(presentation.posture_clip(state, ""), 0.0)
		presentation.animator.seek(0.1, true)
		assert_seated(presentation)

	assert_seated_transitions(presentation)

func assert_seated_transitions(p: Node3D) -> void:
	var rig: Skeleton3D = p.skeleton
	var player: AnimationPlayer = p.animator
	p.reset_pose()
	player.advance(0.3)
	p.set_phone_state(true)
	player.advance(0.04)
	assert(not p.phone_body.is_visible_in_tree())
	p.set_phone_state(false)
	player.advance(0.01)
	assert(not p.phone_body.is_visible_in_tree(), "Early release must not flash the device")
	p.set_phone_state(true)
	player.advance(0.14)
	assert(p.phone_body.is_visible_in_tree())
	player.advance(0.2)
	player.advance(0.2)
	assert(p.active_clip.ends_with("Capture"))
	var head := rig.get_bone_global_pose(p.head_bone)
	var screen: Vector3 = rig.get_bone_global_pose(rig.find_bone("RightHand")) * p.phone_body.position
	var eyes := head.origin + Vector3.UP * (0.10 / 0.48)
	assert(head.basis.z.normalized().dot((screen - eyes).normalized()) > 0.94, "Capture must face the screen")
	p.react()
	for frame in 12:
		player.advance(1.0 / 60.0)
	assert(not p.phone.visible and rig.get_bone_global_pose(p.head_bone).basis.z.y > 0.25)
	player.advance(0.15)
	p.faint()
	for frame in 9:
		player.advance(1.0 / 60.0)
	var recoil := rig.get_bone_global_pose(p.head_bone).basis.z.y
	player.advance(0.5)
	assert_seated(p)
	assert(rig.get_bone_global_pose(p.head_bone).basis.z.y > recoil)
	for side in ["Left", "Right"]:
		var wrist := rig.get_bone_global_pose(rig.find_bone(side + "Hand")).origin
		var hip := rig.get_bone_global_pose(rig.find_bone("Hips")).origin
		assert(wrist.y < hip.y + 0.48 and wrist.z > hip.z, "Hands must fall toward the lap")
	p.reset_pose()
	player.advance(0.3)
	assert(not p.fainted and not p.phone.visible and p.active_clip.ends_with("Idle"))

func assert_distraction_timing() -> void:
	var observer := Passenger.new()
	var twin := Passenger.new()
	observer.timing_seed = 9997
	twin.timing_seed = 9997
	root.add_child(observer)
	root.add_child(twin)
	var cues: Array[int] = [0]
	observer.distraction_ending.connect(func(available: float):
		cues[0] += 1
		assert(available > 0.0 and available <= observer.cue_duration))
	observer.reset_cycle()
	twin.reset_cycle()
	var samples: Array[float] = []
	var warning_samples: Array[float] = []
	for cycle in range(16):
		var duration := observer.phone_duration
		assert(duration >= 2.2 and duration <= 4.8)
		assert(duration == twin.phone_duration, "Timing seeds must reproduce independently of other RNGs")
		assert(observer.cue_duration == twin.cue_duration)
		assert(observer.cue_duration >= 0.25 and observer.cue_duration <= 0.4)
		samples.append(duration)
		warning_samples.append(observer.cue_duration)
		var until_cue := duration - observer.cue_duration + 0.01
		observer.tick(until_cue)
		twin.tick(until_cue)
		assert(observer.phase == Passenger.Phase.PHONE and observer.warning_active)
		assert(cues[0] == cycle + 1, "Emit one public cue per distraction")
		observer.tick(0.1)
		twin.tick(0.1)
		assert(cues[0] == cycle + 1)
		observer.tick(observer.remaining)
		twin.tick(twin.remaining)
		assert(observer.phase == Passenger.Phase.TURNING)
		for sector in range(3):
			observer.tick(observer.remaining)
			twin.tick(twin.remaining)
			assert(observer.watches(sector))
			observer.tick(observer.remaining)
			twin.tick(twin.remaining)
		assert(observer.phase == Passenger.Phase.PHONE and not observer.warning_active)
	assert(samples.min() < 3.0 and samples.max() > 3.4, "Include both short and long photo opportunities")
	assert(warning_samples.max() - warning_samples.min() > 0.05, "Cue durations must actually vary within the cap")
	observer.queue_free()
	twin.queue_free()

func take_photo(actor: Node3D) -> void:
	var previous: int = actor.photos
	actor.request_capture(false)
	actor.request_capture(true)
	actor.tick(actor.capture_time, false)
	assert(actor.photos == previous)
	actor.request_capture(false)
	assert(actor.photos == previous + 1)

func expire(arena: Node3D) -> void:
	arena.time_left = 0.05
	arena.passenger.phase = Passenger.Phase.PHONE
	arena.passenger.remaining = 1.0
	arena.advance(0.06)
	assert(arena.finished and arena.time_left == 0.0)

func assert_reading_variation(arena: Node3D) -> void:
	var reader = arena.passenger.presentation
	var attention_time: float = arena.passenger.remaining
	var attention_phase: int = arena.passenger.phase
	reader.pose_bag.clear()
	reader.reading_profile = -1
	var seen: Array[int] = []
	for step in range(8):
		var previous: int = reader.reading_profile
		reader.choose_reading_profile()
		assert(reader.reading_profile != previous)
		if step < 4:
			seen.append(reader.reading_profile)
	assert(seen.all(func(p): return seen.count(p) == 1))
	reader.set_phone_state(false)
	var hidden: int = reader.reading_profile
	reader._process(4.0)
	assert(reader.reading_profile == hidden and not reader.phone.visible)
	reader.begin_reading()
	reader._process(2.0)
	assert(arena.passenger.remaining == attention_time and arena.passenger.phase == attention_phase)

func assert_independent_mouths(arena: Node3D) -> void:
	var appearance = arena.player.presentation.appearance
	var a = arena.player.presentation
	var b = arena.actors[1].presentation
	a.set_expression(a.Appearance.FaceExpression.HAPPY)
	var other_frame: int = b.face_material.get_shader_parameter("expression_frame")
	for shape in a.Appearance.Mouth.values():
		a.set_mouth(shape)
		assert(a.face_material.get_shader_parameter("expression_frame") == appearance.happy_frame)
		assert(a.face_material.get_shader_parameter("mouth_frame") == appearance.mouth_frames[shape])
		assert(b.face_material.get_shader_parameter("expression_frame") == other_frame)
	for subject in [a,b]:
		assert(subject.face_material.get_shader_parameter("mouth_atlas") == subject.appearance.mouth_atlas)
	assert(a.face_material != b.face_material)
	a.react()
	assert(a.face_pose.mouth_override == -1)
	a.set_mouth(a.Appearance.Mouth.OPEN)
	assert(a.face_pose.mouth_override == -1, "Reaction must take priority over speaking")
	a.reset_pose()
	a.set_mouth(a.Appearance.Mouth.ROUND)
	a.faint()
	a.set_mouth(a.Appearance.Mouth.OPEN)
	assert(a.face_pose.mouth_override == -1 and a.face_pose.mouth_shape == appearance.default_mouth_for(appearance.expression_frame_for(a.Appearance.FaceExpression.DEFEAT)))
	a.reset_pose()

func assert_passenger_turns(arena: Node3D) -> void:
	var reader = arena.passenger.presentation
	reader.set_process(false)
	var origin: Vector3 = reader.global_position
	var clock: float = arena.passenger.remaining
	var rig: Skeleton3D = reader.skeleton
	var last_idle := -1
	for angle in [-1.1, 1.1, -2.8, 2.8]:
		reader.rotation.y = 0.0
		reader.begin_scan_turn(angle, arena.passenger.warning_duration)
		reader.animator.stop()
		reader.animator.play(reader.turn_clip, 0.0)
		assert(reader.turn_active and not reader.turn_lower_only and not reader.phone.visible)
		assert(reader.active_clip == reader.turn_clip and reader.turn_clip.begins_with("PassengerTurn"))
		var animation: Animation = reader.animator.get_animation(reader.turn_clip)
		var first_feet: Array[Vector3] = []
		var maximum_foot_motion := 0.0
		var initial_hips_yaw := 0.0
		var previous_fraction := 0.0
		for fraction in [0.0, 0.25, 0.5, 0.75, 0.98]:
			reader.advance_turn((fraction - previous_fraction) * reader.turn_duration)
			previous_fraction = fraction
			reader.animator.seek(animation.length * fraction, true)
			reader.animator.advance(0.0)
			assert(reader.global_position.is_equal_approx(origin), "Turning cannot move the gameplay anchor")
			var hips := rig.get_bone_global_pose(rig.find_bone("Hips"))
			if fraction == 0.0:
				initial_hips_yaw = hips.basis.get_euler().y
			assert(absf(wrapf(hips.basis.get_euler().y - initial_hips_yaw, -PI, PI)) < 0.12, "Authored yaw must be removed to prevent double turning")
			for side in range(2):
				var foot := rig.get_bone_global_pose(rig.find_bone("LeftFoot" if side == 0 else "RightFoot")).origin * 0.48
				if fraction == 0.0:
					first_feet.append(foot)
				maximum_foot_motion = maxf(maximum_foot_motion, foot.distance_to(first_feet[side]))
		assert(maximum_foot_motion > 0.05, "Turns must actually step, not just rotate a frozen pose: %s / %f" % [reader.turn_clip, maximum_foot_motion])
		reader.advance_turn(reader.turn_duration)
		assert(not reader.turn_active and absf(wrapf(reader.rotation.y - angle, -PI, PI)) < 0.001)
		assert(reader.active_clip.begins_with("PassengerWatch") and reader.watch_idle_index != last_idle)
		last_idle = reader.watch_idle_index
	reader.rotation.y = 1.1
	reader.begin_reading(arena.passenger.warning_duration)
	assert(reader.turn_active and reader.turn_lower_only and reader.phone.visible)
	reader.advance_turn(reader.turn_duration * 0.5)
	reader.animator.advance(0.0)
	assert(reader.active_clip != reader.turn_clip, "Reading retains its upper-body phone animation while legs turn")
	reader.advance_turn(reader.turn_duration)
	assert(not reader.turn_active and absf(reader.rotation.y) < 0.001 and reader.phone.visible)
	assert(arena.passenger.remaining == clock, "Turn presentation cannot change gameplay timing")
	reader.set_process(true)

func assert_pepper_spray() -> void:
	var arena = make_match(3)
	arena.bots.clear()
	var effects = arena.pepper_effects
	effects.set_process(false)
	var reader = arena.passenger.presentation
	reader.set_process(false)
	var emitted: Array[int] = []
	var sounds: Array[AudioStream] = []
	effects.burst_started.connect(func(slot: int, _origin: Vector3, _face: Vector3): emitted.append(slot))
	effects.burst_started.connect(func(_slot: int, _origin: Vector3, _face: Vector3): sounds.append(effects.spray_audio.stream))
	take_photo(arena.player)
	var clock: float = arena.time_left
	var attention: float = arena.passenger.remaining
	arena.player.request_capture(true)
	arena.player.tick(0.0, true)
	assert(arena.player.eliminated and effects.active_target == arena.player)
	effects.enqueue(arena.player)
	effects.enqueue(arena.actors[1])
	assert(effects.pending.is_empty(), "Do not duplicate punishment or spray an innocent actor")
	effects.advance(effects.AIM_TIME + 0.01)
	reader.animator.stop()
	reader.animator.play("PassengerPepper", 0.0)
	reader.animator.seek(0.2, true)
	reader.animator.advance(0.0)
	assert(reader.pepper_mount.visible and not reader.phone.visible)
	assert(not effects.spray_audio.playing, "Aiming cannot play the discharge sound early")
	effects.advance(effects.RAISE_TIME + 0.01)
	assert(effects.burst != null and effects.burst.visible and emitted == [0])
	assert(effects.spray_audio.playing and effects.SPRAY_SOUNDS.has(effects.spray_audio.stream))
	assert(effects.spray_audio.attenuation_model == AudioStreamPlayer3D.ATTENUATION_DISABLED and effects.spray_audio.attenuation_filter_db == 0.0)
	assert(is_equal_approx(effects.spray_audio.volume_db, effects.SOUND_GAIN_DB[effects.last_sound]))
	assert(effects.spray_audio.global_position.is_equal_approx(effects.burst.source_position))
	assert(effects.burst.source_position.is_equal_approx(reader.pepper_nozzle.global_position))
	assert(effects.burst.source_position.distance_to(reader.face_position()) > 0.25, "The spray must come from an extended can, away from the passenger's face")
	assert(effects.burst.face_position.is_equal_approx(arena.player.presentation.face_position()))
	assert(effects.burst.stream.mesh is ArrayMesh and effects.burst.face_mist.mesh is ArrayMesh)
	assert(effects.burst.stream_material.shader == effects.burst.SmokeShader, "Use the supplied PYROLUX smoke shader")
	assert(effects.burst.stream_material.get_shader_parameter("kind") == 1)
	assert(effects.burst.face_material.get_shader_parameter("delay") == effects.burst.TRAVEL_TIME)
	var direction: Vector3 = effects.burst.stream_material.get_shader_parameter("em_y")
	var velocity: Vector3 = effects.burst.stream_material.get_shader_parameter("velocity")
	var path: Vector3 = effects.burst.face_position - effects.burst.source_position
	assert(direction.dot(path.normalized()) > 0.99 and is_equal_approx(velocity.y * effects.burst.TRAVEL_TIME, path.length()), "Shader emission must travel from the real nozzle toward the face")
	effects.advance(0.13)
	assert(effects.burst.face_material.get_shader_parameter("age") > effects.burst.TRAVEL_TIME)
	assert(arena.player.photos == 1 and not arena.actors[1].eliminated)
	for slot in [1, 2]:
		arena.actors[slot].request_capture(true)
		arena.actors[slot].tick(0.0, true)
	assert(arena.finished and effects.pending.size() == 2)
	effects.advance(effects.TOTAL_TIME)
	for slot in [1, 2]:
		assert(effects.active_target == arena.actors[slot])
		effects.advance(effects.AIM_TIME + effects.RAISE_TIME + 0.01)
		assert(effects.burst != null and effects.burst.face_position.is_equal_approx(arena.actors[slot].presentation.face_position()))
		effects.advance(effects.TOTAL_TIME)
	assert(emitted == [0, 1, 2] and effects.active_target == null and effects.burst == null)
	assert(not effects.spray_audio.playing)
	assert(sounds.size() == 3 and sounds.all(func(sound): return sounds.count(sound) == 1), "Use all three variations before recycling the bag")
	var previous_sound: AudioStream = sounds.back()
	for actor in arena.actors:
		var presentation = actor.presentation
		assert(presentation.fainted and not presentation.phone.visible)
		assert(presentation.face_material.get_shader_parameter("expression_frame") == presentation.appearance.expression_frame_for(presentation.Appearance.FaceExpression.DEFEAT))
		presentation.animator.advance(0.8)
		var head: Basis = presentation.skeleton.get_bone_global_pose(presentation.head_bone).basis
		assert(head.z.dot(Vector3.UP) > 0.7, "The fainted seated head must lean back, looking upward")
		presentation.set_phone_state(true)
		presentation.react()
		presentation.celebrate()
		presentation._process(2.0)
		assert(presentation.active_clip.ends_with("Faint") and not presentation.phone.visible, "Fainting persists until replay")
	assert(arena.time_left == clock and arena.passenger.remaining == attention, "Reaction presentation cannot consume gameplay time or change phases")
	arena.start_round()
	arena.advance(3.0)
	for actor in arena.actors:
		assert(not actor.presentation.fainted)
		assert(actor.presentation.face_material.get_shader_parameter("expression_frame") == actor.presentation.appearance.neutral_frame)
	arena.player.request_capture(true)
	arena.player.tick(0.0, true)
	effects.advance(effects.AIM_TIME + effects.RAISE_TIME + 0.01)
	assert(effects.burst != null)
	assert(effects.spray_audio.stream != previous_sound and effects.spray_audio.playing, "A new bag cannot repeat the last sound")
	arena.start_round()
	arena.advance(3.0)
	effects.advance(5.0)
	assert(effects.burst == null and effects.active_target == null and effects.pending.is_empty())
	assert(not reader.pepper_active and not reader.pepper_mount.visible and not arena.player.eliminated)
	assert(not effects.spray_audio.playing, "Replay cancels the spray audio")
	arena.queue_free()

func assert_attention_boundaries() -> void:
	var arena = make_match(3)
	arena.bots.clear()
	arena.passenger.distraction_min = 4.8
	arena.passenger.distraction_max = 4.8
	arena.passenger.remaining = 0.2
	arena.player.request_capture(true)
	arena.advance(8.0)
	assert(arena.player.eliminated and arena.player.photos == 0, "A long frame cannot skip a dangerous phase and award a photo")
	arena.start_round()
	arena.advance(3.0)
	arena.passenger.remaining = 1.55
	arena.player.request_capture(true)
	arena.advance(1.5)
	arena.player.request_capture(false)
	arena.advance(0.1)
	assert(arena.player.photos == 1 and not arena.player.eliminated, "A photo completed before the unsafe boundary remains valid")
	arena.queue_free()

func assert_focus_release() -> void:
	var actor := Participant.new()
	root.add_child(actor)
	var missed: Array[int] = [0]
	actor.focus_missed.connect(func(): missed[0] += 1)
	for offset in [-0.081, -0.08, 0.0, 0.08, 0.081]:
		actor.reset_round()
		actor.request_capture(true)
		actor.tick(actor.capture_time * sqrt(1.0 + offset), false)
		assert(actor.photos == 0 and actor.raised)
		var expected := 1 if absf(offset) <= actor.FOCUS_TOLERANCE else 0
		var previous_misses := missed[0]
		actor.request_capture(false)
		assert(actor.photos == expected and missed[0] == previous_misses + 1 - expected)
		assert(not actor.raised and actor.progress == 0.0 and not actor.eliminated)
		actor.request_capture(false)
		assert(actor.photos == expected and missed[0] == previous_misses + 1 - expected)
	# Equal time intervals move the ring farther near the target than at the start.
	actor.reset_round()
	actor.request_capture(true)
	actor.tick(actor.capture_time * 0.25, false)
	var early_travel: float = actor.focus_amount()
	actor.tick(actor.capture_time * 0.5, false)
	var before_final: float = actor.focus_amount()
	actor.tick(actor.capture_time * 0.25, false)
	assert(actor.focus_amount() - before_final > early_travel * 3.0)
	assert(actor.in_focus() and actor.photos == 0)
	actor.cancel_capture()
	actor.reset_round()
	actor.request_capture(true)
	actor.tick(actor.capture_time, false)
	actor.cancel_capture()
	actor.request_capture(false)
	assert(actor.photos == 0 and not actor.raised, "Focus loss cancels even a perfectly aligned hold")
	actor.request_capture(true)
	actor.tick(actor.capture_time, false)
	actor.request_capture(false, false)
	assert(actor.eliminated and actor.photos == 0, "Unsafe release must catch before awarding a focused photo")
	actor.queue_free()

func assert_rare_poster() -> void:
	var arena = make_match(3)
	arena.scenery.poster_rng.seed = 905
	var reference := RandomNumberGenerator.new()
	reference.seed = 905
	var rare_count := 0
	var attention: float = arena.passenger.remaining
	var clock: float = arena.time_left
	var material: StandardMaterial3D = arena.scenery.route_map_material
	for index in range(200):
		var expected: bool = reference.randf() < arena.scenery.EASTER_EGG_CHANCE
		assert(arena.scenery.roll_route_poster() == expected)
		assert(material.albedo_texture == (arena.scenery.CONNECTION_POSTER if expected else arena.scenery.ROUTE_MAP))
		rare_count += int(expected)
	assert(rare_count > 0 and rare_count < 40, "The rare poster must appear sometimes while the route map remains usual")
	var selected: Texture2D = material.albedo_texture
	arena.advance(0.2)
	assert(material.albedo_texture == selected, "Poster cannot reroll during the round")
	assert(is_equal_approx(arena.time_left, clock - 0.2) and is_equal_approx(arena.passenger.remaining, attention - 0.2))
	# Replay consumes exactly one draw from the dedicated presentation RNG.
	var expected: bool = reference.randf() < arena.scenery.EASTER_EGG_CHANCE
	arena.start_round()
	arena.advance(3.0)
	assert(material == arena.scenery.route_map_material)
	assert(material.albedo_texture == (arena.scenery.CONNECTION_POSTER if expected else arena.scenery.ROUTE_MAP))
	arena.queue_free()

func run() -> void:
	assert_rare_poster()
	assert_focus_release()
	assert_attention_boundaries()
	assert_distraction_timing()
	assert_pepper_spray()
	await process_frame
	var actor := Participant.new()
	root.add_child(actor)
	actor.request_capture(true)
	actor.tick(0.8, false)
	assert(actor.raised and actor.photos == 0 and actor.progress > 0.0)
	actor.request_capture(false)
	assert(actor.progress == 0.0 and not actor.raised)
	actor.request_capture(true)
	actor.tick(actor.capture_time, false)
	assert(actor.photos == 0 and actor.in_focus(), "Holding alone never saves a photo")
	actor.request_capture(false)
	assert(actor.photos == 1)
	actor.request_capture(true)
	actor.tick(10.0, false)
	assert(actor.photos == 1 and actor.raised, "Holding past focus cannot save or repeat photos")
	actor.request_capture(false)
	assert(actor.photos == 1 and not actor.eliminated, "Late release misses without eliminating")
	actor.request_capture(false)
	assert(actor.photos == 1, "Duplicate releases cannot score")
	for photo in range(3):
		take_photo(actor)
	assert(actor.photos == 4, "Photos have no three-photo cap")
	actor.request_capture(true)
	actor.tick(1.4, false)
	actor.tick(0.1, true)
	assert(actor.eliminated and actor.stopped and actor.photos == 4 and actor.progress == 0.0)
	for retry in range(3):
		actor.request_capture(false)
		actor.request_capture(true)
		actor.tick(20.0, false)
	assert(actor.photos == 4 and not actor.raised and not actor.requested, "Caught actors never recover within the round")
	actor.reset_round()
	take_photo(actor)
	assert(not actor.eliminated and actor.photos == 1)
	actor.stop()
	actor.request_capture(true)
	actor.tick(5.0, false)
	assert(actor.photos == 1 and not actor.requested)
	actor.queue_free()
	var cue_match = make_match(6)
	cue_match.bots.clear()
	cue_match.player.request_capture(true)
	cue_match.player.tick(1.3, false)
	cue_match.passenger.remaining = cue_match.passenger.cue_duration + 0.05
	cue_match.advance(0.1)
	assert(cue_match.passenger.warning_active and not cue_match.player.eliminated)
	assert(cue_match.passenger.presentation.attention_warning)
	cue_match.advance(0.11)
	cue_match.player.request_capture(false)
	assert(cue_match.player.photos == 1, "Release in focus during the cue saves a real photo")
	cue_match.left_pressed = true
	cue_match.update_local_capture()
	cue_match.advance(cue_match.passenger.remaining)
	assert(cue_match.player.eliminated and cue_match.player.photos == 1 and not cue_match.player.raised)
	assert(not cue_match.finished and cue_match.living_actors().size() == 5)
	cue_match.passenger.phase = Passenger.Phase.PHONE
	cue_match.left_pressed = true
	cue_match.update_local_capture()
	assert(not cue_match.player.requested)
	cue_match.queue_free()
	await process_frame
	for count in range(1, 7):
		var arena = make_match(count, 1, count - 1)
		assert(arena.actors.size() == count and arena.bots.size() == count - 1)
		assert(arena.player == arena.actors[count - 1])
		assert(arena.camera.projection == Camera3D.PROJECTION_ORTHOGONAL)
		assert(signf(arena.camera.position.x) == signf(arena.player.position.x), "All three seats on each bench must use the same camera side")
		assert(arena.time_left == 45.0 and arena.hud.clock_label.text == "0:45")
		assert(arena.scenery.find_children("*", "WorldEnvironment", true, false).size() == 1)
		for candidate in arena.actors:
			assert(candidate.get_script() == Participant)
			assert(candidate.presentation.seated_variant == candidate.slot)
			var portrait: Texture2D = candidate.presentation.appearance.hud_portrait
			assert(portrait != null, "Every subway participant needs a scoreboard portrait")
			assert(portrait.get_height() == 2 * portrait.get_width(), "Expected active and eliminated portraits")
			assert_seated(candidate.presentation)
			const Clips = preload("res://scripts/minigames/japan_subway/subway_animation_library.gd")
			const ModularLook = preload("res://scripts/characters/base15_appearance.gd")
			var modular := candidate.presentation.appearance is ModularLook
			assert(candidate.presentation.animator.get_animation_library("") == (Clips.base15_library if modular else Clips.library))
			assert(candidate.presentation.face_material != arena.passenger.presentation.face_material)
		assert(arena.passenger.presentation.seated_variant == -1)
		arena.bots.clear()
		for photo in range(4):
			take_photo(arena.player)
		arena.check_round_end()
		assert(not arena.finished and arena.player.photos == 4, "Photo count cannot finish a timed round")
		expire(arena)
		assert(arena.winner_team == arena.player.team_id)
		assert(arena.hud.result.visible)
		assert(arena.hud.result_title.text == ("TIME'S UP!" if count == 1 else "YOU WIN!"))
		var old_phase: int = arena.passenger.phase
		arena.advance(20.0)
		assert(arena.passenger.phase == old_phase and arena.player.photos == 4)
		var previous_look = arena.actors[0].presentation.appearance
		var previous: Array = arena.actors.map(func(a): return a.presentation.seated_variant)
		arena.hud.replay_button.pressed.emit()
		arena.advance(3.0)
		assert(not arena.finished and arena.player.photos == 0 and not arena.player.eliminated)
		assert(arena.time_left == arena.round_duration and arena.hud.clock_panel.visible)
		assert(arena.hud.route.progress == 0.0 and arena.hud.route.totals.count(0) == count)
		assert(arena.actors[0].presentation.appearance != previous_look)
		var selected: Array = arena.actors.map(func(a): return a.presentation.seated_variant)
		for index in range(selected.size()):
			assert(selected.count(selected[index]) == 1 and selected[index] != previous[index])
		arena.player.request_capture(true)
		arena.player.tick(0.0, true)
		assert(arena.player.eliminated and arena.living_actors().size() == count - 1)
		assert(arena.finished == (count == 1), "Local elimination cannot finish a shared round while other actors live")
		for candidate in arena.living_actors():
			candidate.request_capture(true)
			candidate.tick(0.0, true)
		assert(arena.finished and arena.winning_teams.is_empty(), "Everyone caught ends early without a winner")
		arena.queue_free()
		await process_frame
	# Clamp the final step so unfinished captures cannot complete after the deadline.
	var deadline = make_match(1)
	deadline.round_duration = 0.5
	deadline.start_round()
	deadline.advance(3.0)
	deadline.passenger.remaining = 5.0
	deadline.player.request_capture(true)
	deadline.advance(2.0)
	assert(deadline.finished and deadline.player.photos == 0 and not deadline.player.eliminated)
	assert(not deadline.player.raised and deadline.player.progress == 0.0)
	deadline.round_duration = 1.5
	deadline.start_round()
	deadline.advance(3.0)
	deadline.passenger.remaining = 5.0
	deadline.player.request_capture(true)
	deadline.advance(2.0)
	deadline.player.request_capture(false)
	assert(deadline.finished and deadline.player.photos == 0, "Timeout cancels a held focus, even if aligned")
	deadline.queue_free()
	await process_frame
	# High saved scores do not let a caught contestant win.
	var ranking = make_match(3)
	ranking.bots.clear()
	for photo in range(5):
		take_photo(ranking.player)
	for photo in range(2):
		take_photo(ranking.actors[1])
	take_photo(ranking.actors[2])
	assert(ranking.hud.route.totals[0] == 5 and ranking.hud.route.totals[2] == 1)
	ranking.hud.route.update_route(4.5,45.0)
	assert(ranking.hud.route.urgent and is_equal_approx(ranking.hud.route.progress,0.9))
	ranking.player.request_capture(true)
	ranking.player.tick(0.0, true)
	assert(not ranking.finished)
	expire(ranking)
	assert(ranking.winner_team == 1 and ranking.player.photos == 5)
	assert(ranking.hud.result_title.text == "CAUGHT!")
	ranking.queue_free()
	await process_frame
	var tied = make_match(5)
	tied.bots.clear()
	take_photo(tied.player)
	take_photo(tied.actors[1])
	expire(tied)
	assert(tied.winning_teams.size() == 2 and tied.winning_teams.has(0) and tied.winning_teams.has(1))
	assert(tied.hud.result_title.text == "TIE!")
	tied.queue_free()
	await process_frame
	var teams = make_match(6, 3)
	assert(teams.actors[0].presentation.appearance.shirt != teams.actors[1].presentation.appearance.shirt)
	assert_independent_mouths(teams)
	assert_reading_variation(teams)
	assert_passenger_turns(teams)
	for candidate in teams.actors:
		assert_seated_actions(candidate.presentation)
	for variant in range(6, Character.SEATED_VARIANTS.size()):
		var presentation := Character.new()
		presentation.seated_variant = variant
		presentation.position = teams.actors[4].position
		presentation.rotation = teams.actors[4].presentation.rotation
		root.add_child(presentation)
		assert_seated_actions(presentation)
		presentation.queue_free()
	teams.bots.clear()
	take_photo(teams.player)
	take_photo(teams.actors[1])
	teams.player.request_capture(true)
	teams.player.tick(0.0, true)
	assert(not teams.finished and teams.living_actors(0).size() == 2, "Caught local player cannot eliminate surviving allies")
	expire(teams)
	assert(teams.winner_team == 0 and teams.player.eliminated)
	assert(teams.hud.result_title.text == "CAUGHT!")
	teams.start_round()
	teams.advance(3.0)
	for candidate in teams.living_actors(0):
		take_photo(candidate)
		candidate.request_capture(true)
		candidate.tick(0.0, true)
	assert(not teams.finished)
	expire(teams)
	assert(teams.winner_team == 1, "A fully caught team cannot win with banked photos")
	teams.queue_free()
	await process_frame
	var uneven = make_match(5, 3)
	uneven.bots.clear()
	for candidate in uneven.actors:
		take_photo(candidate)
	expire(uneven)
	assert(uneven.winning_teams.size() == 2, "Uneven teams compare photos per starting member")
	uneven.queue_free()
	await process_frame
	var simulation = make_match(5)
	for step in range(3000):
		simulation.advance(1.0 / 60.0)
		if simulation.finished:
			break
	assert(simulation.finished and simulation.time_left == 0.0)
	assert(simulation.actors.any(func(a): return a.photos > 0), "Bots must complete actual photos during the timed round")
	assert(simulation.actors.any(func(a): return a.eliminated))
	var scores: Array = simulation.actors.map(func(a): return a.photos)
	simulation.advance(10.0)
	assert(scores == simulation.actors.map(func(a): return a.photos))
	simulation.queue_free()
	await process_frame
	print("PASS: timed subway captures, permanent elimination, deadline boundaries, 1–6 roster, scores, ties, teams, bots, poses and replay")
	print("TEST_RESULT: PASS")
	quit(0)
