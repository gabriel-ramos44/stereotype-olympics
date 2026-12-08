extends Node3D

func material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	return mat

func block(at: Vector3, size: Vector3, color: Color, solid := true) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material(color)
	mesh.position = at
	add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		body.position = at
		body.add_child(collision)
		add_child(body)

func _ready() -> void:
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("c5d9df")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("e4edf5")
	settings.ambient_light_energy = 0.4
	settings.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.environment = settings
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -30, 0)
	sun.light_color = Color("fff4e6")
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	add_child(sun)
	block(Vector3(0, -0.25, 0), Vector3(34, 0.5, 44), Color("cfac80"))
	block(Vector3(0, 0.015, 0), Vector3(13, 0.03, 33), Color("b5a28b"), false)
	for x in [-12.8, 12.8]:
		block(Vector3(x, 0.6, 0), Vector3(0.4, 1.2, 35), Color("bc7958"))
	for z in [-17.8, 17.8]:
		block(Vector3(0, 0.6, z), Vector3(26, 1.2, 0.4), Color("bc7958"))
	for side in [-1, 1]:
		for i in range(5):
			var model: Node3D = load("res://assets/kenney_modular-buildings/Models/GLB format/building-sample-house-%s.glb" % ["a", "b", "c"][i % 3]).instantiate()
			model.position = Vector3(side * 15, 0, -14 + i * 7)
			model.rotation.y = -side * PI / 2
			model.scale = Vector3.ONE * 2.6
			add_child(model)
			for mesh in model.find_children("*", "MeshInstance3D", true, false):
				mesh.create_trimesh_collision()
			# Saffron and teal market awnings along the courtyard.
			block(Vector3(side * 10.3, 2.6, -13 + i * 7), Vector3(3, 0.12, 2.4), Color("cd7547") if i % 2 == 0 else Color("438d86"), false)
			for dz in [-1.05, 1.05]:
				block(Vector3(side * 9.0, 1.25, -13 + i * 7 + dz), Vector3(0.09, 2.5, 0.09), Color("795642"))
	# Tricolor pennants, a light visual cue while mechanics remain the focus.
	for z in [-5, 6]:
		for i in range(19):
			var x := -11.0 + i * 1.2
			block(Vector3(x, 4.6 - 0.7 * sin(float(i) / 18 * PI), z), Vector3(0.65, 0.4, 0.035), [Color("ec8d3c"), Color("fff3dd"), Color("4c936d")][i % 3], false)
	for at in [Vector3(-5, 0.55, 0), Vector3(5, 0.55, -3)]:
		block(at, Vector3(1.5, 1.1, 1.5), Color("a87851"))
