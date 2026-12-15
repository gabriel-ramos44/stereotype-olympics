extends Node3D

var materials := {}

func _ready() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("bcdce8")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("dfedf2")
	environment.ambient_light_energy = 0.25
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 0.65
	sun.shadow_enabled = true
	add_child(sun)
	block("Floor", Vector3(0, -0.2, 0), Vector3(20, 0.4, 18), Color("bcc9c8"))
	block("NorthWall", Vector3(0, 0.65, -9), Vector3(20, 1.3, 0.4), Color("82acbf"))
	block("SouthWall", Vector3(0, 0.65, 9), Vector3(20, 1.3, 0.4), Color("82acbf"))
	block("WestWall", Vector3(-10, 0.65, 0), Vector3(0.4, 1.3, 18), Color("82acbf"))
	block("EastWall", Vector3(10, 0.65, 0), Vector3(0.4, 1.3, 18), Color("82acbf"))
	block("WestObstacle", Vector3(-4, 0.7, 0), Vector3(1.6, 1.4, 3), Color("d2c3ac"))
	block("EastObstacle", Vector3(4, 0.7, 0), Vector3(1.6, 1.4, 3), Color("d2c3ac"))
	# Flush floor markings, without additional physics or gameplay zones.
	for x in [-6, -2, 2, 6]:
		block("FloorLine", Vector3(x, 0.006, 0), Vector3(0.035, 0.01, 17.5), Color("dce5e2"), false)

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
