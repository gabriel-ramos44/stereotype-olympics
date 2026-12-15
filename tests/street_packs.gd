extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.section_count = 1
	root.add_child(arena)
	var traffic = arena.traffic
	traffic.set_physics_process(false)
	traffic.traffic_seed = 1701
	traffic.reset()
	assert(traffic.scooter_packs.groups.size() >= 8 and traffic.scooter_packs.groups.size() <= 24)
	var follower_group := {}
	for group in traffic.scooter_packs.groups:
		assert(group.members.size() >= 1 and group.members.size() <= 3)
		if group.members.size() > 1:
			follower_group = group
		for i in range(1, group.members.size()):
			var ahead = group.members[i - 1]
			var bike = group.members[i]
			var gap: float = fposmod((ahead.position.x - bike.position.x) * bike.direction, 72)
			assert(absf(gap - group.spacings[i]) < 0.001)
			assert(gap > bike.dimensions.x + 1.2, "Pack spacing remains safe")
	var slow := false
	var fast := false
	for i in 24:
		var ratio: float = traffic.vehicles[i].cruise_speed / traffic.SPEEDS[i / 4]
		slow = slow or ratio < 0.85
		fast = fast or ratio > 1.1
	assert(slow and fast, "A round has visibly different car speed profiles")
	var group: Dictionary = follower_group
	var follower = group.members[1]
	var ahead = group.members[0]
	follower.position.x -= follower.direction * 4
	assert(traffic.scooter_packs.desired_speed(follower) > follower.cruise_speed + 1, "A separated scooter tries to recover its pack")
	ahead.speed = 0
	follower.position.x = ahead.position.x - follower.direction * group.spacings[1]
	traffic.lane_changes.update_speed(follower, 0.1)
	assert(follower.speed < follower.cruise_speed, "Followers brake when their leader is blocked")
	traffic.reset()
	# Measure actual passage at a crossing in both directions over more than two laps.
	traffic.lane_changes_enabled = false
	var passages := [[], []]
	for tick in 700:
		var previous := {}
		for index in [0, 2]:
			for slot in 6:
				var bike = traffic.vehicles[24 + index * 6 + slot]
				previous[bike] = bike.position.x
		traffic.step(0.02)
		for index in [0, 2]:
			for slot in 6:
				var bike = traffic.vehicles[24 + index * 6 + slot]
				if previous[bike] * bike.direction < 0 and bike.position.x * bike.direction >= 0:
					passages[index / 2].append(tick * 0.02)
	for times in passages:
		assert(times.size() >= 12, "Several complete packs must pass the crossing")
		var short_gap := false
		var long_gap := false
		for i in range(1, times.size()):
			var gap: float = times[i] - times[i - 1]
			short_gap = short_gap or (gap > 0.1 and gap < 0.5)
			long_gap = long_gap or gap > 0.7
		assert(short_gap and long_gap, "Passing scooters form bursts separated by real crossing windows")
	var sizes := {}
	var spacings := []
	for seed_value in [1701, 42, 99, 7]:
		traffic.traffic_seed = seed_value
		traffic.reset()
		for pack in traffic.scooter_packs.groups:
			sizes[pack.members.size()] = true
			for i in range(1, pack.spacings.size()):
				spacings.append(pack.spacings[i])
	assert(sizes.size() == 3, "Traffic must include solos, pairs and trios")
	spacings.sort()
	assert(spacings[-1] - spacings[0] > 2.0, "Individual following gaps must visibly vary")
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
