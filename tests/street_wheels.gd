extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var arena = load("res://scenes/street_crossing.tscn").instantiate()
	arena.section_count = 1
	root.add_child(arena)
	arena.traffic.set_physics_process(false)
	for vehicle in arena.traffic.vehicles:
		if vehicle.motorcycle:
			for stand in vehicle.model.find_children("*_stand", "MeshInstance3D", true, false):
				assert(not stand.visible, "Moving scooters hide the parking stand")
			var rider = vehicle.model.get_node("Rider")
			var rig: Skeleton3D = rider.rig
			var seat: Node3D = vehicle.model.find_child("seat_rider", true, false)
			assert(rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hips")).origin).distance_to(seat.global_position) < 0.001)
			for side in ["Left", "Right"]:
				var suffix := "L" if side == "Left" else "R"
				var hand := rig.to_global(rig.get_bone_global_pose(rig.find_bone(side + "Hand")).origin)
				var knuckle := rig.to_global(rig.get_bone_global_pose(rig.find_bone(side + "HandIndex1")).origin)
				var grip: Node3D = vehicle.model.find_child("grip_" + suffix, true, false)
				assert(hand.lerp(knuckle, 0.5).distance_to(grip.global_position) < 0.025, "Rider palms must touch the grips")
				var foot := rig.to_global(rig.get_bone_global_pose(rig.find_bone(side + "Foot")).origin)
				var support: Node3D = vehicle.model.find_child("foot_" + suffix, true, false)
				assert(foot.distance_to(support.global_position + Vector3.UP * 0.035) < 0.025, "Feet must reach the scooter supports")
		assert(vehicle.wheels.wheels.size() == (2 if vehicle.motorcycle else 4), "All model variants expose their wheels")
		var animation = vehicle.wheels
		animation.reset()
		var front_count := 0
		for wheel in animation.wheels:
			if wheel.front:
				front_count += 1
		assert(front_count == (1 if vehicle.motorcycle else 2))
		var first = animation.wheels[0]
		var origin: Vector3 = first.node.position
		animation.advance(first.radius * 0.5, 0.05, 0.1)
		assert(absf(first.angle - 0.5) < 0.001, "Rotation follows distance / tire radius")
		assert(first.node.position == origin, "The wheel rotates around its hub")
		assert(animation.steering > 0.01)
		for wheel in animation.wheels:
			var unspun: Basis = wheel.node.basis * (Basis(Vector3.RIGHT, wheel.angle) * wheel.rest).inverse()
			assert(absf(unspun.get_euler().y - (animation.steering if wheel.front else 0.0)) < 0.001, "Only front tires steer")
		var angle: float = first.angle
		animation.advance(0, 0, 0.5)
		assert(first.angle == angle, "Stopped vehicles do not roll their wheels")
		animation.advance(0.5, -0.1, 0.2)
		assert(animation.steering < 0, "The front tires countersteer on turn exit")
		vehicle.reset()
		assert(first.angle == 0 and first.node.basis.is_equal_approx(first.rest) and animation.steering == 0)
	var car = arena.traffic.vehicles[0]
	var other = arena.traffic.vehicles[1]
	car.begin_change(1, 3)
	car.change_time = car.PREPARATION_TIME
	car.advance(0.1)
	assert(car.wheels.wheels[0].angle > 0 and car.wheels.steering != 0, "Real vehicle movement drives the animation")
	assert(other.wheels.wheels[0].angle == 0, "Wheel state belongs to each vehicle")
	car.speed = 0
	car.change_target = -1
	var angle: float = car.wheels.wheels[0].angle
	car.advance(0.1)
	assert(car.wheels.wheels[0].angle == angle)
	arena.queue_free()
	await process_frame
	print("TEST_RESULT: PASS")
	quit()
