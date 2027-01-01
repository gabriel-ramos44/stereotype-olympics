extends SceneTree
## End of the race on both maps: arrivals, places, time limit, replicas, sparse seats and practice.
const Championship = preload("res://scripts/multiplayer/championship.gd")
const SEATS := [0, 3, 5]

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func open(map: String, slot := 0, online := true, parent: Node = root) -> Node:
	var arena: Node = load("res://scenes/kangaroo_%s.tscn" % map).instantiate()
	arena.capture_mouse = false
	arena.countdown_seconds = 0
	arena.team_size = 3
	if online:
		arena.set_meta("online", true)
		arena.set_meta("local_slot", slot)
	parent.add_child(arena)
	if online:
		for i in 6:
			if i not in SEATS:
				var actor = arena.actors[i]
				actor.set_meta("vacant", true)
				actor.hide()
				actor.active = false
				actor.set_physics_process(false)
				actor.mounted_contact.collision_layer = 0
	return arena

func open_replica(map: String, slot: int) -> Node:
	var view := SubViewport.new()
	view.own_world_3d = true
	root.add_child(view)
	var arena := open(map, slot, true, view)
	arena.set_physics_process(false)
	for actor in arena.actors:
		actor.set_physics_process(false)
		actor.network_replica = true
	return arena

## What network_match.gd sends, through the same serialization.
func sync(host: Node, replica: Node) -> void:
	var state: Dictionary = bytes_to_var(var_to_bytes({"race": [host.race.progress, host.race.places, host.race.total, host.race.stages], "match": host.match_state(), "positions": host.actors.map(func(actor): return actor.position)}))
	replica.race.progress = state.race[0]
	replica.race.places = state.race[1]
	replica.race.total = state.race[2]
	replica.race.stages = state.race[3]
	for i in 6:
		replica.actors[i].position = state.positions[i]
	replica.apply_match_state(state.match)
	if host.finished and not replica.finished:
		replica.finish_replica()

## Lands on the required checkpoints, up to the given number of them.
func ride(arena: Node, slot: int, count := 99) -> void:
	var race = arena.race
	var pads: Array = [race.checkpoint, race.second_checkpoint, race.turn, race.second_checkpoint, race.checkpoint, race.home] if race.circuit else [race.checkpoint, race.turn, race.checkpoint, race.home]
	for pad in pads.slice(0, count):
		var point: Vector3 = race.turn_origin if pad == race.turn else race.home.to_global(Vector3(0, .52, -4)) if pad == race.home else pad.to_global(pad.get_meta("checkpoint_origin"))
		arena.actors[slot].reset_at(point + Vector3.RIGHT * (slot - 2.5) * .7)
		await frames(12)

func run() -> void:
	for map in ["course", "circuit"]:
		await race(map)
		await time_limit(map)
		await practice(map)
		print("PASS: ", map)
	print("TEST_RESULT: PASS")
	quit()

func race(map: String) -> void:
	var host := open(map)
	var replica := open_replica(map, 3)
	replica.names = {0: "Gabriel", 3: "Ana", 5: "Joao"}
	await frames(8)
	var sides := {}
	var gaps: Array[float] = []
	for actor in host.actors:
		sides[actor.team_id] = true
		gaps.append(host.participant_start(host.actors.find(actor)).distance_to(host.get_node("Course/Route").get_child(1).global_position))
	assert(sides.size() == 6, "Each racer is alone")
	assert(gaps.max() - gaps.min() < .06, "Every lane starts equally far from the first landing")
	# The same draw everywhere, over all the lanes, without favouring a seat.
	var lanes := {}
	for draw_seed in range(1, 60):
		host.draw_grid(draw_seed)
		replica.draw_grid(draw_seed)
		assert(host.grid == replica.grid)
		for rider in host.grid:
			assert(host.actors[rider].position.distance_to(host.participant_start(rider)) < .001)
		lanes[host.grid.find(0)] = true
	assert(lanes.size() == host.grid.size(), "Any seat can start in any lane")
	var middle := Vector3.ZERO
	for rider in host.grid:
		middle += host.participant_start(rider) / host.grid.size()
	assert(absf((Basis(Vector3.UP, -host.initial_yaw) * (middle - host.spawn_origin)).x) < .01, "Empty seats leave no gap, so the riders stay centred")
	assert(host.grid.all(func(rider): return not host.actors[rider].has_meta("vacant")))
	await ride(host, 3)
	assert(host.race.arrivals == [3] and not host.finished, "The race goes on after the first arrival")
	assert(host.race.places[3] == 1)
	assert(host.actors[3].mounted_contact.collision_layer == 0, "An arrived racer cannot get in the way")
	sync(host, replica)
	assert(replica.hud.result.title == "1ST!" and replica.hud.result.won and replica.hud.result.callout)
	assert(replica.watched == replica.player and replica.player.visual.visible)
	replica.switch_watch(1)
	assert(replica.watched == replica.player and replica.hud.caption.label.is_empty(), "A late click does not skip the arrival")
	# Input from the player no longer controls the racer, who waits at the back of the deck.
	for i in 400:
		host.actors[3].move_input = Vector2(0, 1)
		host.actors[3].view_yaw = 1.0
		host.actors[3].jump_held = true
		await physics_frame
	assert(host.actors[3].position.distance_to(host.rest_spot(0)) < .3 and host.actors[3].is_on_floor())
	await ride(host, 5, 1)
	assert(host.race.progress[5] > host.race.progress[0])
	sync(host, replica)
	replica.watch_delay = 0.0
	replica._process(.016)
	assert(replica.watched == replica.actors[5], "The camera follows the leader still racing")
	replica._process(.016)
	assert(replica.camera.global_position.distance_to(replica.actors[5].global_position) < 7)
	assert(not replica.first_person_view.visible)
	await ride(host, 0, 2)
	sync(host, replica)
	replica._process(.016)
	assert(replica.watched == replica.actors[5], "The camera stays a moment before changing rider")
	replica.watch_delay = 0.0
	replica._process(.016)
	assert(replica.watched == replica.actors[0], "The camera follows whoever takes the lead")
	assert(replica.hud.caption.label == "Gabriel" and replica.hud.caption.seat == 0)
	# A click picks another rider, and the leader no longer takes the camera back.
	for step in [1, 1, -1]:
		replica.switch_watch(step)
	assert(replica.watched == replica.actors[5] and replica.hud.caption.label == "Joao")
	replica.watch_delay = 0.0
	replica._process(5.0)
	assert(replica.watched == replica.actors[5] and replica.race.progress[0] > replica.race.progress[5])
	await ride(host, 0)
	assert(host.race.arrivals == [3, 0] and not host.finished)
	sync(host, replica)
	replica.switch_watch(1)
	assert(replica.watched == replica.actors[5], "Only riders still racing can be picked")
	await ride(host, 5)
	assert(host.finished and host.race.arrivals == [3, 0, 5], "Vacant seats do not hold the race")
	var times: Array = host.race.finish_times
	assert(times[0] > 0 and times[0] < times[1] and times[1] < times[2])
	var placed := Championship.placed(host.match_report())
	assert(placed.map(func(entry): return entry.slot) == [3, 0, 5])
	assert(placed.map(func(entry): return entry.points) == [10, 7, 5])
	assert(placed[1].value == times[1])
	var before: float = host.race.elapsed
	await frames(20)
	assert(host.race.elapsed == before, "The clock stops with the race")
	sync(host, replica)
	assert(replica.finished and replica.hud.result.title == "FINISH!" and replica.hud.result.note == "You finished 1st" and replica.hud.result.won)
	assert(not replica.hud.clock.visible and not replica.race_hud.visible and replica.hud.caption.label.is_empty())
	assert(Championship.placed(replica.match_report()) == placed)
	host.queue_free()
	replica.get_parent().queue_free()
	await frames(3)

func time_limit(map: String) -> void:
	var host := open(map)
	var replica := open_replica(map, 5)
	await frames(8)
	await ride(host, 0)
	await ride(host, 5, 1)
	var ahead: float = host.race.progress[5]
	# Being further along the track without the checkpoints earns nothing past the next one.
	host.actors[3].reset_at(host.race.turn_origin + Vector3.UP * 6)
	await frames(2)
	assert(host.race.progress[3] < .5 and host.race.progress[3] <= host.race.milestones[1])
	host.actors[3].reset_at(host.to_global(host.participant_start(3)))
	await frames(8)
	assert(host.race.progress[3] < ahead)
	host.race.elapsed = host.race_duration - .05
	await frames(10)
	assert(host.finished and host.time_left() == 0.0 and host.race.arrivals == [0])
	assert(not host.actors[3].active and not host.actors[5].active)
	var placed := Championship.placed(host.match_report())
	assert(placed.map(func(entry): return entry.slot) == [0, 5, 3], "Unfinished racers rank by distance")
	assert(placed.map(func(entry): return entry.points) == [10, 3, 2])
	assert(placed[1].value == -1 and placed[1].share == .5)
	sync(host, replica)
	assert(replica.hud.result.title == "TIME'S UP!" and replica.hud.result.note == "You did not finish" and not replica.hud.result.won)
	host.queue_free()
	replica.get_parent().queue_free()
	await frames(3)

func practice(map: String) -> void:
	var arena := open(map, 0, false)
	await frames(8)
	await ride(arena, 0)
	assert(arena.finished and arena.hud.result.title == "FINISH!", "Parked mounts do not hold the practice race")
	assert(arena.hud.result.list.buttons.map(func(button): return button.text) == ["Race Again", "Main Menu"])
	arena.hud.result.list.buttons[0].pressed.emit()
	assert(not arena.finished and arena.race.arrivals.is_empty() and arena.race.elapsed == 0 and arena.watched == null)
	assert(arena.hud.clock.visible and arena.race_hud.visible and not arena.hud.result.visible)
	assert(not arena.player.visual.visible and arena.player.active and arena.player.mounted_contact.collision_layer == 2)
	assert(arena.player.position.distance_to(arena.participant_start(0)) < .01)
	await frames(8)
	assert(not arena.finished and arena.race.elapsed > 0)
	arena.queue_free()
	await frames(3)
