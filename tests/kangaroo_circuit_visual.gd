extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func capture(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://tests/kangaroo-circuit-%s.png" % label)

func run() -> void:
	var arena = load("res://scenes/kangaroo_circuit.tscn").instantiate()
	arena.capture_mouse = false
	root.add_child(arena)
	for tick in 10:
		await physics_frame
	await capture("start")
	arena.first_person = true
	arena.player.visual.visible = false
	await process_frame
	await capture("first-person")
	arena.first_person = false
	arena.player.visual.visible = true
	arena.first_person_view.present(0, false, Vector3.ZERO)
	arena.set_process(false)
	var route: Node3D = arena.get_node("Course/Route")
	var bounds := AABB(Vector3.ZERO, Vector3.ZERO)
	for marker: Node3D in route.get_children():
		bounds = bounds.expand(marker.global_position)
	var center := bounds.get_center()
	arena.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	arena.camera.size = maxf(bounds.size.z + 20, (bounds.size.x + 24) / (1280.0 / 720.0))
	arena.camera.position = center + Vector3.UP * 180
	arena.camera.look_at(center, Vector3.FORWARD)
	await capture("overview")
	arena.camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	for section in 6:
		var target: Vector3 = route.get_child(section * 8 + 4).global_position
		arena.camera.position = target + Vector3(12, 14, 16)
		arena.camera.look_at(target)
		await capture("section%d" % (section + 1))
	arena.camera.position = Vector3(114,55,40)
	arena.camera.look_at(Vector3(27,0,-40))
	await capture("coast")
	for label in ["Shark","Crocodile"]:
		var swimmer: Node3D = arena.get_node("Course/AustralianCoast/"+label)
		swimmer.set_process(false)
		var before := swimmer.position
		swimmer._process(2.0)
		assert(swimmer.position.distance_to(before) > .5,"Marine wildlife travels through the water")
		arena.camera.global_position = swimmer.global_position+Vector3(5,7,7)
		arena.camera.look_at(swimmer.global_position)
		await process_frame
		await capture(label.to_lower())
		if label == "Crocodile":
			var skeleton: Skeleton3D = swimmer.find_children("*","Skeleton3D",true,false)[0]
			var tail := skeleton.find_bone("Bone.005")
			assert(tail >= 0)
			var animation: AnimationPlayer = swimmer.find_children("*","AnimationPlayer",true,false)[0]
			animation.seek(0,true)
			var pose := skeleton.get_bone_pose_rotation(tail)
			animation.seek(1.5,true)
			assert(pose.angle_to(skeleton.get_bone_pose_rotation(tail)) > .1,"The crocodile tail articulates during swimming")
			await capture("crocodile-tail")
		swimmer.set_process(true)
	var sun: DirectionalLight3D = arena.get_node("Course/Sun")
	var toward_sun := sun.global_basis.z.normalized()
	assert(toward_sun.x > 0 and toward_sun.y > .30 and toward_sun.y < .42)
	var sky_material: ShaderMaterial = arena.get_node("Course/WorldEnvironment").environment.sky.sky_material
	var ocean_material: ShaderMaterial = arena.get_node("Course/AustralianCoast/Ocean").material_override
	assert(toward_sun.is_equal_approx(sky_material.get_shader_parameter("sun_direction")))
	assert(toward_sun.is_equal_approx(ocean_material.get_shader_parameter("sun_direction")))
	arena.camera.position = Vector3(-6,3,9)
	arena.camera.look_at(arena.camera.position+toward_sun*150)
	await capture("sunset")
	arena.camera.position = Vector3(-5,3,-24)
	arena.camera.look_at(Vector3(-22,-9,-43))
	await capture("surf-before")
	for frame in 120:
		await process_frame
	await capture("surf-after")
	arena.set_process(true)
	for route_index in [12, 17, 28, 36]:
		arena.player.reset_at(route.get_child(route_index).global_position)
		var outgoing: Vector3 = route.get_child(route_index + 1).global_position - route.get_child(route_index).global_position
		arena.yaw = atan2(-outgoing.x, -outgoing.z)
		arena.player.view_yaw = arena.yaw
		for tick in 8:
			await physics_frame
		await capture("rider%d" % route_index)
		arena.first_person = true
		arena.player.visual.visible = false
		await process_frame
		await capture("eyes%d" % route_index)
		arena.first_person = false
		arena.player.visual.visible = true
	arena.reset()
	arena.set_process(false)
	for actor in arena.actors:
		actor.set_physics_process(false)
		var tint := StandardMaterial3D.new()
		tint.albedo_color = Color(.1,.7,1,.24)
		tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for shape: CollisionShape3D in actor.mounted_contact.get_children():
			var preview := MeshInstance3D.new()
			var capsule := CapsuleMesh.new()
			capsule.radius = shape.shape.radius
			capsule.height = shape.shape.height
			preview.mesh = capsule
			preview.transform = shape.transform
			preview.material_override = tint
			actor.mounted_contact.add_child(preview)
	arena.camera.position = Vector3(4,2.6,5)
	arena.camera.look_at(Vector3(0,1,1.5))
	await capture("mounted-colliders")
	arena.set_process(true)
	root.size = Vector2i(960, 540)
	await process_frame
	await capture("small")
	arena.queue_free()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	print("TEST_RESULT: PASS")
	quit()
