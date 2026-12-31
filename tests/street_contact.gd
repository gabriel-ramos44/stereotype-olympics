extends SceneTree
## Knockdowns and grabs shared by contact minigames, checked in the real crossing.

var arena: Node3D
var player: CharacterBody3D
var ally: CharacterBody3D
var target: CharacterBody3D
var fall_axis := Vector3.ZERO
var palm_gaps := {}

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func pair(offset := Vector3.FORWARD) -> void:
	arena.reset_positions()
	await frames(3)
	for i in arena.actors.size():
		arena.actors[i].position = Vector3(-8 + i * 2, 0.02, 11.5)
	await frames(3)
	player.position = Vector3(0, 0.02, 10)
	target.position = player.position + offset
	await frames(5)

func hold() -> void:
	await pair(Vector3.FORWARD * 0.75)
	assert(player.grab.request())
	await frames(8)
	assert(player.grab.target == target and target.grab.holder == player)

func released() -> bool:
	return not player.grab.is_holding() and not target.grab.is_held()

func run() -> void:
	arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.team_size = 3
	arena.section_count = 1
	root.add_child(arena)
	arena.start()
	arena.set_bots_enabled(false)
	arena.traffic.set_physics_process(false)
	for bot in arena.bots:
		bot.set_physics_process(false)
	player = arena.player
	ally = arena.actors[1]
	target = arena.actors[3]
	await check_knockdowns()
	await check_fall_direction()
	await check_grabs()
	arena.queue_free()
	await frames(3)
	print("TEST_RESULT: PASS")
	quit()

func check_knockdowns() -> void:
	arena.vary_knockdown_time = false
	arena.knockdown_chance = 1.0
	await pair()
	assert(not ally.receive_push(player, Vector3.FORWARD), "Allied pushes are disabled")
	target.view_yaw = PI
	target.visual.rotation.y = 0
	assert(arena.request_street_push(player))
	await frames(14)
	assert(target.knockdown_time > 0 and target.body_shape.shape.height < 1, "A landed push can knock the target down")
	assert(target.current_clip == "Push Fall Back", "Frontal contact chooses the backward fall")
	assert(not target.request_push() and not target.grab.request(), "A fallen actor cannot act")
	assert(not target.receive_push(player, Vector3.FORWARD, true), "A fallen actor cannot be chain knocked down")
	await frames(60)
	assert(target.knockdown_time == 0 and target.body_shape.shape.height > 1.7, "Target gets up and restores collision")
	assert(target.protection_time > 0 and target.health == 1, "Recovery is protected and a fall deals no damage")
	await pair()
	assert(target.receive_push(player, Vector3.FORWARD, true))
	assert(target.current_clip == "Push Fall Forward", "Rear contact chooses the forward fall")
	assert(target.animator.get_animation_library("") == player.animator.get_animation_library(""), "Fall clips are shared between instances")
	var clip: Animation = target.animator.get_animation("Push Fall Forward")
	for track in clip.get_track_count():
		if clip.track_get_type(track) == Animation.TYPE_POSITION_3D and String(clip.track_get_path(track).get_concatenated_subnames()) == "Hips":
			var from := clip.position_track_interpolate(track, 0)
			for time in [0.15, 0.35, 0.6, 0.9]:
				var sample := clip.position_track_interpolate(track, time)
				assert(Vector2(sample.x, sample.z).distance_to(Vector2(from.x, from.z)) < 0.001, "Clips cannot add physical displacement")
	arena.pause()
	var paused: float = target.knockdown_time
	await frames(10)
	assert(target.knockdown_time == paused, "Pause freezes the fall")
	arena.reset_positions()
	assert(target.knockdown_time == 0, "Reset cancels a fall")
	arena.start()
	arena.vary_knockdown_time = true
	arena.recovery_rng.seed = 42
	var durations := {}
	for i in 12:
		await pair()
		arena.resolve_push(player, Vector3.FORWARD)
		assert(target.knockdown_duration >= 0.9 and target.knockdown_duration <= 1.201)
		durations[snappedf(target.knockdown_duration, 0.01)] = true
	assert(durations.size() == 3, "Landed pushes use all three durations")
	arena.knockdown_chance = 0.2
	arena.knockdown_rng.seed = 42
	var falls := 0
	for i in 20:
		await pair()
		arena.resolve_push(player, Vector3.FORWARD)
		falls += int(target.knockdown_time > 0)
	assert(falls > 0 and falls < 20, "Normal chance produces both falls and ordinary pushes")

func check_fall_direction() -> void:
	var rig: Skeleton3D = target.push_pose.get_skeleton()
	target.push_pose.modification_processed.connect(func():
		var head := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin)
		var hips := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hips")).origin)
		fall_axis = Vector3(head.x - hips.x, 0, head.z - hips.z))
	for yaw in [0.0, 1.1]:
		for angle in [0.0, PI * 0.5, PI, -PI * 0.5, PI * 0.25]:
			await pair()
			target.view_yaw = yaw - PI
			target.visual.rotation.y = yaw
			var impulse := Basis(Vector3.UP, yaw + angle) * Vector3.BACK
			assert(target.receive_push(player, impulse, true))
			await create_timer(0.31).timeout
			assert(fall_axis.length() > 0.4 and fall_axis.normalized().dot(impulse) > 0.95, "Fall must follow the impulse: yaw=%s angle=%s axis=%s" % [yaw, angle, fall_axis])

func check_grabs() -> void:
	var rig: Skeleton3D = player.push_pose.get_skeleton()
	player.push_pose.modification_processed.connect(func():
		if player.grab.is_holding():
			for side in ["Right", "Left"]:
				var wrist := rig.to_global(rig.get_bone_global_pose(rig.find_bone(side + "Hand")).origin)
				var knuckle := rig.to_global(rig.get_bone_global_pose(rig.find_bone(side + "HandIndex1")).origin)
				palm_gaps[side] = wrist.lerp(knuckle, 0.5).distance_to(player.grab.contact_point(target, -1.0 if side == "Right" else 1.0)))
	await hold()
	assert(not ally.grab.attach(target), "Another holder cannot take the same participant")
	assert(not target.request_push() and not target.grab.request())
	await create_timer(0.3).timeout
	assert(palm_gaps.size() == 2 and palm_gaps.values().max() < 0.035, "Both palms must touch the torso: %s" % palm_gaps)
	await frames(110)
	assert(released() and target.grab.protection > 0, "Maximum duration releases both actors")
	await hold()
	assert(target.receive_push(ally, Vector3.LEFT) and released(), "Another opponent can free the victim")
	await hold()
	assert(player.receive_push(target, Vector3.BACK) and released(), "A hit on the holder releases the grip")
	await hold()
	var scenery := arena.get_child(0)
	scenery.block("GrabBreakWall", Vector3(0, 1, 9.62), Vector3(2, 2, 0.1), Color.GRAY)
	await frames(3)
	assert(released(), "A new obstruction breaks the grip")
	scenery.get_node("GrabBreakWall").queue_free()
	await frames(2)
	await hold()
	arena.pause()
	assert(released(), "Pause or focus loss lets go")
	arena.start()
	await hold()
	arena.reset_positions()
	assert(released() and player.grab.cooldown == 0, "Reset clears the grip")
	await pair(Vector3.FORWARD * 3.0)
	ally.position = Vector3(0, 0.02, 9.25)
	await frames(3)
	assert(not player.grab.request(), "Allies cannot be grabbed")
