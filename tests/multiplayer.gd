extends SceneTree
const Match = preload("res://scripts/multiplayer/network_match.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	for game in range(5):
		# The remote guest has an opposing team, and there are also human allies.
		var authority := Match.new()
		root.add_child(authority)
		authority.setup(game, 3, [0, 3, 1], 0, true, false, 9571)
		var countdown_state := {}
		var guest: Node3D = authority.arena.actors[3]
		assert(authority.arena.actors.size() == 6)
		assert(authority.arena.actors[2].has_meta("vacant"))
		assert(guest.team_id != authority.arena.actors[0].team_id)
		# Only India has allies. The subway and the street are free for all.
		if game in [0, 4]:
			var sides := {}
			for actor in authority.arena.actors:
				sides[actor.team_id] = true
			assert(sides.size() == 6)
		else:
			assert(authority.arena.actors[1].team_id == authority.arena.actors[0].team_id)
		assert(not guest.is_player)
		await physics_frame
		if game == 0:
			countdown_state = authority.snapshot()
			assert(countdown_state.countdown > 0.0 and not authority.arena.started)
			authority.receive_input(3,Vector2.ZERO,0,0,64)
			await physics_frame
			assert(not guest.raised and not authority.arena.round_chime.playing)
			authority.receive_input(3,Vector2.ZERO,0,0,0)
			await physics_frame
			authority.arena.advance(authority.arena.countdown_left)
			authority.arena.passenger.phase = 0
			authority.arena.passenger.remaining = 10.0
			for tick in 90:
				authority.receive_input(3, Vector2.ZERO, 0, 0, 64)
				await physics_frame
			authority.receive_input(3, Vector2.ZERO, 0, 0, 0)
			await physics_frame
			await physics_frame
			assert(guest.photos == 1)
		elif game == 1:
			authority.arena.countdown_left = 0.0
			for tick in 10:
				authority.receive_input(3, Vector2.ZERO, PI / 2.0, 0, 64)
				await physics_frame
			authority.receive_input(3, Vector2.ZERO, PI / 2.0, 0, 0)
			for tick in 35:
				await physics_frame
			assert(guest.ammo == 3)
		else:
			if game in [2, 3] and authority.arena.race:
				authority.arena.race.countdown = 0.0
			var before := guest.position
			for tick in 30:
				authority.receive_input(3, Vector2(0, -1), 0.0, 0.0, 1 if game in [2, 3] else 0)
				await physics_frame
			assert(guest.position.distance_to(before) > 0.1)
		if game == 4:
			authority.arena.crashes[guest].cancel()
			guest.position.z = authority.arena.FINISH_Z - 0.2
			authority.arena.check_finish()
			assert(authority.arena.arrivals == [3] and not authority.arena.finished, "Vacant seats never cross, but the others still race")
		var state := authority.snapshot()
		assert(state.actors.size() == 6)
		var host_looks := []
		if game == 0:
			for actor in authority.arena.actors:
				host_looks.append(actor.presentation.appearance)
		root.remove_child(authority)
		authority.free()
		var replica := Match.new()
		root.add_child(replica)
		replica.setup(game, 3, [0, 3, 1], 3, false, false, 9571)
		if game == 0:
			for seat in 6:
				assert(host_looks[seat] == replica.arena.actors[seat].presentation.appearance)
			var first = replica.arena.actors[0].presentation.appearance
			var second = replica.arena.actors[3].presentation.appearance
			assert(first.hair != second.hair and first.shirt != second.shirt)
			replica.apply_snapshot(countdown_state)
			assert(not replica.arena.started and replica.arena.hud.countdown.visible)
		replica.apply_snapshot(state)
		assert(replica.arena.player == replica.arena.actors[3])
		assert(not replica.arena.actors[2].visible)
		if game == 0:
			assert(replica.arena.started and replica.arena.round_chime.playing)
			assert(replica.arena.player.photos == 1)
		elif game == 1:
			assert(replica.arena.player.ammo == 3)
		else:
			assert(replica.arena.player.velocity.is_equal_approx(state.actors[3].v))
		if game == 4:
			assert(replica.arena.arrivals == [3] and replica.arena.time_left == state.time and replica.arena.hud.result.title == "1ST!")
			state.finished = true
			state.standings = [3, 0, 1]
			replica.apply_snapshot(state)
			assert(replica.arena.hud.result.title == "TIME'S UP!" and replica.arena.hud.result.note == "You finished 1st")
		await process_frame
		root.remove_child(replica)
		replica.free()
		print("PASS: game ", game)
	print("TEST_RESULT: PASS")
	quit()
