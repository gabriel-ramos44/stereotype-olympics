extends SceneTree
const Batch = preload("res://scripts/minigames/street/street_vehicle_batch.gd")
var baseline: Image
var baseline_draws := 0
var baseline_street_draws := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1280, 720)
	for optimized in [false, true]:
		Batch.enabled = optimized
		var arena = load("res://scenes/street_crossing.tscn").instantiate()
		arena.section_count = 1
		root.add_child(arena)
		arena.traffic.set_physics_process(false)
		arena.hud.show_help(false)
		arena.briefing.close()
		arena.briefing.body.hide() # Without waiting for the panel to leave.
		for vehicle in arena.traffic.vehicles:
			vehicle.visible = false
		var selected := []
		for i in 9:
			selected.append(arena.traffic.vehicles[i])
		for i in [24, 27, 34]:
			selected.append(arena.traffic.vehicles[i])
		for i in selected.size():
			var vehicle = selected[i]
			vehicle.visible = true
			vehicle.position.x = (i % 4 - 1.5) * 5.8
			vehicle.position.z = (i / 4 - 1) * 5.5
			vehicle.model.rotation.y = PI * 0.5
			vehicle.wheels.advance(0.17, 0.02 if not vehicle.motorcycle else 0.0, 0.1)
		arena.camera.set_process(false)
		arena.camera.size = 28
		arena.camera.position = Vector3(13, 23, 20)
		arena.camera.look_at(Vector3.ZERO)
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image()
		var draws := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		picture.save_png("res://tests/street-vehicles-" + ("batched" if optimized else "original") + ".png")
		if not optimized:
			baseline = picture
			baseline_draws = draws
		else:
			var original := baseline.get_data()
			var merged := picture.get_data()
			var error := 0.0
			var changed := 0
			var samples := 0
			# Sample every fourth pixel, including bodywork, glass, riders and shadows.
			for offset in range(0, original.size(), 16):
				var difference := 0
				for channel in 3:
					difference += absi(original[offset + channel] - merged[offset + channel])
				error += difference
				changed += int(difference > 48)
				samples += 1
			print("VEHICLE_RENDER ", JSON.stringify({"original_draws": baseline_draws, "batched_draws": draws, "mean_channel_error": error / (samples * 3), "changed_pixel_ratio": float(changed) / samples}))
			assert(draws < baseline_draws * 0.65, "Opaque body batches must materially reduce draw calls")
			assert(error / (samples * 3) < 1.5 and float(changed) / samples < 0.01, "Batching must preserve the original appearance")
		arena.traffic.traffic_seed = 1701
		arena.traffic.reset()
		for vehicle in arena.traffic.vehicles:
			vehicle.visible = true
		arena.camera.size = 15
		arena.camera.position = Vector3(12, 22.4, 14)
		arena.camera.look_at(Vector3(0, 0.4, -4))
		for i in 10:
			await process_frame
		await RenderingServer.frame_post_draw
		var street_draws := root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		if not optimized:
			baseline_street_draws = street_draws
		else:
			print("STREET_RENDER ", JSON.stringify({"original_draws": baseline_street_draws, "batched_draws": street_draws}))
			assert(street_draws < baseline_street_draws * 0.7, "Normal street framing must also benefit from batching")
			var first = arena.traffic.vehicles[0].model.find_child("BatchedBody", true, false)
			var repeated = arena.traffic.vehicles[9].model.find_child("BatchedBody", true, false)
			assert(first.mesh == repeated.mesh, "Repeated models must share their immutable body mesh")
		arena.queue_free()
		await process_frame
	Batch.enabled = true
	print("TEST_RESULT: PASS")
	quit()
