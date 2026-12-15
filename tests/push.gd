extends SceneTree

var arena: Node3D
var landed := 0

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func pair_at(origin := Vector3(0, 0.02, 2), target := Vector3(0, 0.02, 0.85)) -> void:
	arena.reset_positions()
	arena.player.position = origin
	arena.actors[1].position = target
	await frames(4)

func run() -> void:
	arena = load("res://scripts/minigames/push/push_arena.gd").new()
	root.add_child(arena)
	arena.knockdown_chance = 0
	arena.vary_knockdown_time = false
	arena.start()
	arena.set_bots_enabled(false)
	arena.push_landed.connect(func(_source, _target): landed += 1)
	await pair_at()
	var player = arena.player
	var target = arena.actors[1]
	var before: Vector3 = target.position
	assert(player.request_push())
	assert(not player.request_push(), "Cooldown rejects repeated input")
	await frames(6)
	assert(landed == 0, "Windup must precede contact")
	await frames(14)
	assert(landed == 1 and target.position.z < before.z - 0.04 and target.position.z > before.z - 0.4, "A push must nudge without launching the other body")
	assert(target.health == 1, "Pushes do not deal damage")
	assert(not target.receive_push(player, Vector3.FORWARD), "Protection prevents chained hits")
	await frames(90)
	assert(target.receive_push(player, Vector3.FORWARD), "Protection eventually expires")
	await pair_at(Vector3(0, 0.02, 2), Vector3(0, 0.02, -2))
	var hits := landed
	player.request_push()
	await frames(30)
	assert(landed == hits, "Out of reach must miss")
	await pair_at(Vector3(0, 0.02, 2), Vector3(0, 0.02, 3.3))
	player.request_push()
	await frames(30)
	assert(landed == hits, "Targets behind the source must miss")
	await pair_at(Vector3(0, 0.02, 2), Vector3(1.3, 0.02, 2))
	player.request_push()
	await frames(30)
	assert(landed == hits, "Sideways targets must miss")
	await pair_at(Vector3(0, 0.02, 2), Vector3(0.7, 0.02, 1.1))
	player.request_push()
	await frames(30)
	assert(landed == hits, "Nearby targets outside the narrow cone must miss")
	await pair_at(Vector3(0, 0.02, 2), Vector3(0, 0.02, 0.55))
	player.request_push()
	await frames(30)
	assert(landed == hits, "The previous generous reach must now miss")
	await pair_at()
	# A narrow wall between bodies prevents contact even within reach.
	var scenery := arena.get_child(0)
	scenery.block("TestWall", Vector3(0, 1, 1.35), Vector3(2, 2, 0.12), Color.GRAY)
	await frames(3)
	player.request_push()
	await frames(30)
	assert(landed == hits, "Push cannot pass through a wall")
	scenery.get_node("TestWall").queue_free()
	await frames(2)
	await pair_at(Vector3(0, 0.02, -7.2), Vector3(0, 0.02, -8.4))
	player.request_push()
	await frames(40)
	assert(landed == hits + 1)
	assert(target.position.z >= -8.45, "World collision must stop knockback at the wall")
	assert(absf(target.velocity.z) < 0.1, "Target must recover after impact")
	await pair_at()
	arena.bots[0].set_physics_process(false)
	target.move_input = Vector2.RIGHT
	target.view_yaw = 0
	target.velocity = Vector3(8.5, 0, 0)
	var running_from: Vector3 = target.position
	assert(target.receive_push(player, Vector3.FORWARD))
	await frames(3)
	assert(target.position.x > running_from.x + 0.1 and target.velocity.x > 3, "Impact retains momentum and steering instead of locking a runner")
	assert(target.visual.rotation.y != player.visual.rotation.y, "Impact does not force the target to face the attacker")
	arena.bots[0].set_physics_process(true)
	await pair_at()
	player.request_push()
	target.view_yaw = PI
	assert(player.receive_push(target, Vector3.BACK))
	hits = landed
	await frames(30)
	assert(landed == hits, "Being pushed cancels an unreleased attempt")
	await pair_at()
	player.request_push()
	arena.pause()
	await frames(20)
	assert(landed == hits and not player.active, "Pause freezes gameplay")
	arena.reset_positions()
	assert(player.release_time < 0 and player.cooldown == 0 and player.velocity == Vector3.ZERO)
	arena.start()
	arena.set_bots_enabled(true)
	await frames(240)
	assert(landed > hits, "Bot must approach and land an actual push")
	arena.set_bots_enabled(false)
	await pair_at()
	arena.knockdown_chance = 1.0
	assert(player.request_push())
	await frames(20)
	assert(target.knockdown_time > 0 and target.body_shape.shape.height < 1, "A landed push can knock the target down")
	assert(target.current_clip == "Push Fall Back", "Frontal contact chooses the backward fall")
	assert(not target.request_push(), "A fallen actor cannot attack")
	assert(not target.receive_push(player, Vector3.FORWARD, true), "A fallen actor cannot be chain knocked down")
	await frames(60)
	assert(target.knockdown_time == 0 and target.body_shape.shape.height > 1.7, "Target gets up and restores collision")
	assert(target.protection_time > 0, "Recovery leaves a protected window")
	assert(target.health == 1, "A fall does not deal damage")
	await pair_at()
	target.visual.rotation.y = PI
	assert(target.receive_push(player, Vector3.FORWARD, true))
	assert(target.current_clip == "Push Fall Forward", "Rear contact chooses the forward fall")
	var fall_clip: Animation = target.animator.get_animation("Push Fall Forward")
	assert(not fall_clip.loop_mode and is_equal_approx(fall_clip.length, target.KNOCKDOWN_DURATION))
	for track in fall_clip.get_track_count():
		var path := fall_clip.track_get_path(track)
		if fall_clip.track_get_type(track) == Animation.TYPE_POSITION_3D and path.get_subname_count() > 0 and path.get_subname(0) == "Hips":
			var start := fall_clip.position_track_interpolate(track, 0)
			for time in [0.15, 0.35, 0.6, 0.9]:
				var sample := fall_clip.position_track_interpolate(track, time)
				assert(Vector2(sample.x, sample.z).distance_to(Vector2(start.x, start.z)) < 0.001, "Animation root motion cannot add physical displacement")
	await pair_at()
	assert(target.receive_push(player, Vector3.FORWARD, true))
	arena.pause()
	var paused_fall: float = target.knockdown_time
	await frames(10)
	assert(target.knockdown_time == paused_fall, "Pause freezes the fall")
	arena.reset_positions()
	assert(target.knockdown_time == 0, "Reset cancels a fall")
	arena.start()
	arena.knockdown_chance = 0.2
	arena.knockdown_rng.seed = 42
	var falls := 0
	for i in 20:
		await pair_at()
		arena.resolve_push(player, Vector3.FORWARD)
		if target.knockdown_time > 0:
			falls += 1
	assert(falls > 0 and falls < 20, "Normal chance produces both falls and ordinary pushes")
	# Extra time is spent lying down; falling and rising keep the same speed.
	await pair_at()
	assert(target.receive_push(player, Vector3.FORWARD, true, 2))
	assert(is_equal_approx(target.knockdown_duration, 1.2))
	assert(is_equal_approx(target.animator.get_animation(target.current_clip).length, 1.2))
	await frames(58)
	assert(target.knockdown_time > 0 and not target.request_push(), "Long variant must still be recovering after the short one would finish")
	await frames(20)
	assert(target.knockdown_time == 0 and target.body_shape.shape.height > 1.7 and target.protection_time > 0, "Long variant restores the body and preserves post-recovery protection")
	arena.vary_knockdown_time = true
	arena.knockdown_chance = 1
	arena.recovery_rng.seed = 42
	var durations := {}
	for i in 12:
		await pair_at()
		arena.resolve_push(player, Vector3.FORWARD)
		assert(target.knockdown_duration >= 0.9 and target.knockdown_duration <= 1.201)
		durations[snappedf(target.knockdown_duration, 0.01)] = true
	assert(durations.size() == 3, "Real landed pushes use all three bounded durations")
	arena.reset_positions()
	assert(target.knockdown_extra_hold == 0 and target.knockdown_time == 0)
	arena.queue_free()
	await frames(2)
	arena = load("res://scripts/minigames/push/push_arena.gd").new()
	arena.team_size = 3
	arena.knockdown_chance = 0
	root.add_child(arena)
	arena.start()
	arena.set_bots_enabled(false)
	await frames(4)
	assert(arena.actors.size() == 6 and arena.living_actors(0).size() == 3)
	player = arena.player
	var ally = arena.actors[1]
	assert(not ally.receive_push(player, Vector3.FORWARD), "Allied pushes are disabled")
	for i in arena.actors.size():
		arena.actors[i].reset_at(Vector3(-7 + i * 2, 0.02, -5))
	player.reset_at(Vector3(0, 0.02, 2))
	ally.reset_at(Vector3(0, 0.02, 0.7))
	var enemy = arena.actors[4]
	enemy.reset_at(Vector3(0, 0.02, -0.5))
	await frames(4)
	assert(not arena.has_sight(player, enemy), "An ally physically blocks reach")
	ally.position = Vector3(-7, 0.02, 3)
	await frames(3)
	enemy.position = Vector3(0, 0.02, 0.7)
	await frames(4)
	player.view_yaw = 0
	assert(player.request_push())
	await frames(25)
	assert(enemy.position.z < 0.65, "Team targeting must use roster, not a duel alias")
	arena.queue_free()
	await frames(2)
	print("TEST_RESULT: PASS")
	quit()
