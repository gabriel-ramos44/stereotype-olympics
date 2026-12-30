extends SceneTree
const Network = preload("res://scripts/multiplayer/network_match.gd")
const Patrol = preload("res://scripts/minigames/kangaroo/maps/spider_patrol.gd")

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
	host.setup(2,3,[0,1,2,3,4,5],0,true)
	client.setup(2,3,[0,1,2,3,4,5],5,false)
	await physics_frame
	var a = host.arena
	var spider = a.spider
	for site in spider.SITES.size():
		spider.select_site(site)
		spider.set_family(site%2==1)
		client.apply_snapshot(host.snapshot())
		assert(client.arena.spider.snapshot() == spider.snapshot())
		assert(client.arena.spider.curve.sample_baked(1.) == spider.curve.sample_baked(1.))
	spider.select_site(0)
	spider.set_family(true)
	var p = spider.patrol
	spider.set_look(1)
	var center: Vector3 = spider.to_global(p.position)
	for i in 6:
		a.actors[i].active = true
		a.actors[i].global_position = center + Vector3(0,0,10-i)
		host.receive_input(i,Vector2.ZERO,0,atan2(.52*spider.animal.scale.y-1.86,10-i),0)
	for step in 3:
		spider.tick(.2,a.actors,a.camera,true)
	assert(p.target == 5 and p.mode == Patrol.Mode.WATCH)
	a.actors[0].global_position = center + Vector3(0,0,4)
	host.receive_input(0,Vector2.ZERO,0,atan2(.52*spider.animal.scale.y-1.86,4),0)
	for step in 5:
		spider.tick(.2,a.actors,a.camera,true)
	assert(p.target == 5 and p.mode == Patrol.Mode.WARN and p.raised > .5)
	client.apply_snapshot(host.snapshot())
	assert(client.arena.spider.snapshot() == spider.snapshot())
	assert(spider.spread > 0. and client.arena.spider.family.young.size()==3)
	p.fall(0,a.actors[0].global_position)
	assert(p.target == 0 and p.mode == Patrol.Mode.DASH)
	var start: Vector3 = p.position
	spider.tick(.1,a.actors,a.camera,true)
	assert(start.distance_to(p.position) > .4)
	client.apply_snapshot(host.snapshot())
	assert(client.arena.spider.snapshot() == spider.snapshot())
	for step in 35:
		spider.tick(.1,a.actors,a.camera,true)
	assert(p.mode == Patrol.Mode.REST and p.target == -1)
	p.fall(1,center)
	assert(p.mode == Patrol.Mode.REST)
	for step in 20:
		spider.tick(.1,a.actors,a.camera,true)
	assert(spider.spread == 0.)
	print("TEST_RESULT: PASS")
	quit()
