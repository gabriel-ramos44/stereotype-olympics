extends SceneTree
const Network = preload("res://scripts/multiplayer/network_match.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var host := Network.new()
	var client := Network.new()
	root.add_child(host)
	var replica_view := SubViewport.new()
	replica_view.own_world_3d = true
	root.add_child(replica_view)
	replica_view.add_child(client)
	host.setup(2,4,[0,2],0,true)
	client.setup(2,4,[0,2],2,false)
	var a = host.arena
	var start: Vector3 = a.player.position
	await create_timer(.3).timeout
	host.controls[0].held = 1
	host.controls[0].move = Vector2(0,-1)
	await create_timer(.25).timeout
	assert(a.player.is_on_floor() and a.player.position.distance_to(start)<.05)
	client.apply_snapshot(host.snapshot())
	assert(client.arena.race.countdown == a.race.countdown and a.race.total == 2)
	assert(client.arena.race_hud.slot == 2)
	while a.race.countdown > .1:
		await physics_frame
	host.controls[0].held = 1
	host.controls[0].time = 0.
	await create_timer(.23).timeout
	assert(a.player.velocity.y > 0)
	host.neutralize(0)
	a.player.reset_at(a.get_node("Course/InnerRoute/Inner3").position)
	a.actors[2].reset_at(a.get_node("Course/Route/Landing4").position)
	await create_timer(.32).timeout
	client.apply_snapshot(host.snapshot())
	await process_frame
	assert(a.race.progress[0]*2>a.race.sections[1] and a.race.progress[0]*2<a.race.sections[2])
	assert(a.race.places[0]==2 and client.arena.race.places[2]==1)
	a.player.reset_at(a.get_node("Course/Route/Finish").position+Vector3.UP)
	await create_timer(.08).timeout
	assert(a.race.progress[0]<.5)
	await create_timer(.5).timeout

	assert(a.race.progress[0]==.5 and a.race.arrivals.is_empty())
	client.apply_snapshot(host.snapshot())
	assert(client.arena.race.stages[0]==2)
	a.player.reset_at(Vector3.DOWN*7)
	await create_timer(.25).timeout
	assert(a.player.position.distance_to(a.race.turn_origin)<.1)
	a.player.reset_at(a.get_node("Course/Route/Landing3").position)
	await create_timer(.2).timeout

	assert(a.race.stages[0]==3 and is_equal_approx(a.checkpoints[a.player].yaw,PI*.5))
	a.player.reset_at(a.spawn_origin)
	await create_timer(.25).timeout
	assert(a.race.progress[0]==1. and a.race.places[0]==1)
	a.reset()
	assert(a.race.countdown==3 and a.race.arrivals.is_empty())
	print("TEST_RESULT: PASS")
	quit()
