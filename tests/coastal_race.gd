extends SceneTree
const Network = preload("res://scripts/multiplayer/network_match.gd")
const Stage = preload("res://scripts/minigames/kangaroo/outback_race.gd").Stage

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var host := Network.new()
	var client := Network.new()
	root.add_child(host)
	var view := SubViewport.new()
	view.own_world_3d = true
	root.add_child(view)
	view.add_child(client)
	host.setup(3,6,[0,1,2,3,4,5],0,true)
	client.setup(3,6,[0,1,2,3,4,5],5,false)
	var a = host.arena
	var rider = a.actors[5]
	var ring = a.boosts.gates[&"S5Jump4"]
	var center: Vector3 = ring.center-Vector3.UP*.95
	var axis: Vector3 = ring.direction
	assert(a.boosts.crossing(center-axis,center+axis)>0.)
	assert(a.boosts.crossing(center+axis,center-axis)==0.)
	var miss := center+axis.cross(Vector3.UP)*2.
	assert(a.boosts.crossing(miss-axis,miss+axis)==0.)
	assert(not a.boosts.visible)
	var origin: Vector3 = rider.position
	host.receive_input(5,Vector2.UP,0,0,1)
	await create_timer(.3).timeout
	client.apply_snapshot(host.snapshot())
	assert(rider.position.distance_to(origin)<.06 and rider.is_on_floor())
	assert(client.arena.race.countdown>2 and client.arena.race_hud.slot==5)
	assert(client.arena.first_person and not client.arena.player.visual.visible)
	while a.race.countdown>.06: await physics_frame
	host.receive_input(5,Vector2.ZERO,0,0,1)
	await create_timer(.17).timeout
	assert(rider.velocity.y>0)
	host.neutralize(5)
	for marker in ["Landing2","Shortcut3","Landing4","Finish"]:
		var branch := "InnerRoute" if marker=="Shortcut3" else "Route"
		rider.reset_at(a.get_node("Course/"+branch+"/"+marker).global_position)
		await create_timer(.24).timeout
		client.apply_snapshot(host.snapshot())
		await process_frame
		# The others stand at the start, nearly level, in whichever order the lanes gave.
		assert(client.arena.race.places[5]==1 and client.arena.race.places.count(1)==1 and a.race.total==6)
		var hud = client.arena.race_hud
		match marker:
			"Landing2": assert(hud.stage==Stage.CHECKED and hud.beacon.visible)
			"Shortcut3": assert(hud.progress*2>a.race.sections[1] and hud.progress*2<a.race.sections[2])
			"Landing4": assert(hud.stage==Stage.SECOND_CHECKED and hud.beacon.global_position.is_equal_approx(a.race.turn_origin))
			"Finish": assert(hud.progress==.5 and hud.stage==Stage.RETURN and a.race.arrivals.is_empty())
	assert(client.arena.boosts.visible and rider.settings==a.movement_settings)
	for index in [32,16,0]:
		var point: Vector3 = a.get_node("Course/Route").get_child(index).global_position
		rider.reset_at(point)
		await create_timer(.24).timeout
		client.apply_snapshot(host.snapshot())
		await process_frame
		var hud = client.arena.race_hud
		if index==0:
			assert(hud.progress==1. and not hud.beacon.visible and a.race.arrivals==[5])
		else:
			assert(hud.stage==(Stage.BACK_SECOND if index==32 else Stage.BACK_CHECKED))
			rider.reset_at(Vector3.DOWN*12)
			await create_timer(.22).timeout
			assert(rider.position.distance_to(point)<.1)
	assert(client.arena.hud.result.title=="1ST!" and client.arena.watched==client.arena.player and not a.finished)
	a.race.elapsed = a.race_duration-.02
	await create_timer(.1).timeout
	client.apply_snapshot(host.snapshot())
	assert(a.finished and client.finished and client.arena.finished)
	assert(client.arena.hud.result.title=="TIME'S UP!" and client.arena.hud.result.note=="You finished 1st")
	a.reset()
	assert(rider.settings==a.movement_settings and a.race.arrivals.is_empty())
	print("TEST_RESULT: PASS")
	quit()
