extends Node3D
const Route = preload("res://scripts/minigames/street/street_route.gd")
var section_count := 2
var materials := {}

func _ready() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("bcdce8")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dce9ff")
	environment.ambient_light_energy = 0.44
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-47, -95, 0)
	sun.light_color = Color("ffe0ba")
	sun.light_energy = 0.67
	sun.light_specular = 0.45
	sun.shadow_blur = 0.85
	sun.shadow_bias = 0.14
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	var bounce := DirectionalLight3D.new()
	bounce.rotation_degrees = Vector3(-12, 56, 0)
	bounce.light_color = Color("ffecd6")
	bounce.light_energy = 0.14
	bounce.light_specular = 0.0
	add_child(bounce)
	var extension := Route.SECTION_LENGTH * (section_count - 1)
	var center := -2.0 - extension * 0.5
	block("Road", Vector3(0, -0.25, center), Vector3(76, 0.5, 52 + extension), Color("53636d"))
	block("StartSidewalk", Vector3(0, 0.012, 15), Vector3(76, 0.02, 14), Color("bdcfc9"), false)
	block("FinishSidewalk", Vector3(0, 0.012, -18 - extension), Vector3(76, 0.02, 12), Color("bdcfc9"), false)
	for section in section_count:
		var offset := -Route.SECTION_LENGTH * section
		block("SafeMedian", Vector3(0, 0.015, -2 + offset), Vector3(76, 0.025, 2), Color("b6c6aa"), false)
		if section > 0:
			block("ConnectingSidewalk", Vector3(0, 0.012, -13.75 + offset + Route.SECTION_LENGTH), Vector3(76, 0.02, 3.5), Color("bdcfc9"), false)
		for z in [4.5, 1.5, -6, -9]:
			paint_row(Vector3(-34, 0.008, z + offset), 18, 4, Vector3(1.68, 0.004, 0.095), Color("e6e4dc"))
		for z in [8.0, -12.0]:
			block("CurbLine", Vector3(0, 0.055, z + offset), Vector3(76, 0.11, 0.19), Color("9ca69b"), false)
	for row in 2:
		var z := Route.finish_z(section_count) + (row - 0.5) * 0.28
		for parity in 2:
			var color := Color("fff4d9") if row == parity else Color("15877c")
			paint_row(Vector3(-18.25 + parity * 0.5, 0.042, z), 37, 1, Vector3(0.5, 0.004, 0.28), color)
	for x in [-18.5, 18.5]:
		# Invisible runner boundaries let traffic continue beyond the playable area.
		block("RunnerLimit", Vector3(x, 1.5, center), Vector3(0.3, 3, 32 + extension), Color("83a6b2"))
		get_child(get_child_count() - 1).get_child(0).visible = false
	block("StartLimit", Vector3(0, 0.4, 13), Vector3(37, 0.8, 0.3), Color("9daaa4"))
	low_curb_visual()
	block("FinishLimit", Vector3(0, 0.4, -18 - extension), Vector3(37, 0.8, 0.3), Color("9daaa4"))
	low_curb_visual()
	var dressing := preload("res://scripts/minigames/street/street_dressing.gd").new()
	dressing.section_count = section_count
	add_child(dressing)
	var planting := preload("res://scripts/minigames/street/street_grass.gd").new()
	planting.section_count = section_count
	add_child(planting)

func paint_row(start: Vector3, count: int, spacing: float, size: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	if not materials.has(color):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		paint.roughness = 0.8
		materials[color] = paint
	box.material = materials[color]
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = box
	row.instance_count = count
	for i in count:
		row.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3.RIGHT * spacing * i))
	var marks := MultiMeshInstance3D.new()
	marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marks.multimesh = row
	marks.position = start
	add_child(marks)

func block(label: String, at: Vector3, size: Vector3, color: Color, solid := true) -> void:
	var body: Node3D = StaticBody3D.new() if solid else Node3D.new()
	body.name = label
	body.position = at
	add_child(body)
	var box := BoxMesh.new()
	box.size = size
	if not materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.8
		materials[color] = material
	box.material = materials[color]
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	body.add_child(mesh)
	if solid:
		var shape := CollisionShape3D.new()
		var collision := BoxShape3D.new()
		collision.size = size
		shape.shape = collision
		body.add_child(shape)
	# Use the requested role, not Godot's auto-renamed duplicate median node name.
	preload("res://scripts/minigames/street/street_ground.gd").apply_to(body, label)

func low_curb_visual() -> void:
	# Keep existing boundary physics, presenting a small curb instead of a blue wall.
	var mesh: MeshInstance3D = get_child(get_child_count() - 1).get_child(0)
	mesh.scale.y = 0.15
	mesh.position.y = -0.34
