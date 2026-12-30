extends SceneTree
## Authoring tool only: saves editable structures, never builds during gameplay.
const Map = preload("res://scripts/minigames/kangaroo/maps/kangaroo_map.gd")
const Checkpoint = preload("res://scripts/minigames/kangaroo/maps/kangaroo_checkpoint.gd")
const Coast = preload("res://tools/kangaroo_coast.gd")
var pier := preload("res://tools/coastal_piers.gd").new()
var course: Node3D
var route: Node3D
var meshes: Dictionary = {}
var shapes: Dictionary = {}
var finishes: Array[Material] = []
var prisms := preload("res://tools/kangaroo_circuit_shapes.gd").new()

func attach(node: Node, parent: Node) -> void:
	parent.add_child(node)
	node.owner = course

func block(label: String, top: Vector3, size: Vector3, color: int, parent: Node3D, yaw := 0.0, checkpoint := false) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = top - Vector3.UP * size.y * 0.5
	body.rotation.y = yaw
	if checkpoint:
		body.set_script(Checkpoint)
		body.respawn_offset = Vector3(0, size.y * 0.5 + 0.02, 0)
		# Body rotation supplies the outgoing heading for recovery.
		body.respawn_yaw = 0.0
	attach(body, parent)
	if not meshes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		meshes[size] = mesh
		var shape := BoxShape3D.new()
		shape.size = size
		shapes[size] = shape
	var visible := MeshInstance3D.new()
	visible.name = "Mesh"
	visible.mesh = meshes[size]
	visible.material_override = pier.deck_material(color!=2,false,0. if color==4 else size.x*.5,size.y*.5)
	attach(visible, body)
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shapes[size]
	attach(collision, body)
	if color in [2,3]:

		var frame := pier.supports("square",top.y,Vector2.ONE,size.x*.5)
		frame.position.y = size.y*.5
		attach(frame,body)
		if label=="Start":
			var rail := pier.starting_rail()
			rail.position.y = size.y*.5
			attach(rail,body)

func mark(label: String, point: Vector3, parent: Node3D) -> void:
	var marker := Marker3D.new()
	marker.name = label
	marker.position = point + Vector3.UP * 0.02
	attach(marker, parent)

func structure(label: String, top: Vector3, kind: String, color: int, parent: Node3D, yaw: float, depth: float, stretch := Vector2.ONE) -> Node3D:
	var assembly := Node3D.new()
	assembly.name = label
	assembly.position = top
	assembly.rotation.y = yaw
	attach(assembly, parent)
	var body := StaticBody3D.new()
	body.name = "Platform"
	body.set_meta("platform_kind", kind)
	attach(body, assembly)
	var resources := prisms.resources(kind, depth, stretch)
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = resources.mesh
	mesh.material_override = pier.deck_material(color==3 or label.ends_with("3") or label.ends_with("6"),kind=="ramp")
	attach(pier.trim(prisms.outline(kind),kind,stretch),body)
	attach(pier.supports(kind,top.y,stretch),body)
	attach(mesh, body)
	for index in resources.collisions.size():
		var collision := CollisionShape3D.new()
		collision.name = "Convex%d" % index
		collision.shape = resources.collisions[index]
		attach(collision, body)
	return assembly

func coastal_materials() -> void:
	for color in [Color("8a7050"),Color("7d7e71")]:
		var rock := ShaderMaterial.new()
		rock.shader = preload("res://scenes/minigames/kangaroo/maps/coast/limestone.gdshader")
		rock.set_shader_parameter("rock_tint",color)
		rock.set_shader_parameter("top_tint",Color("8c8064") if finishes.is_empty() else Color("859080"))
		finishes.append(rock)
	for index in 3:
		var timber := ShaderMaterial.new()
		timber.shader = preload("res://scenes/minigames/kangaroo/maps/coast/timber.gdshader")
		timber.set_shader_parameter("wood_tint",[Color("827051"),Color("a78c4b"),Color("625a48")][index])
		timber.set_shader_parameter("painted",index == 2)
		finishes.append(timber)

func own_children(node: Node) -> void:
	for child in node.get_children():
		child.owner = course
		own_children(child)

func obstacles(assembly: Node3D, section: int, step: int) -> void:
	# Solid sidewalls rise above jump apex. Gates remain open above the mounted rider.
	if section == 2 and step in [0, 2, 4, 6]:
		for side in [-1, 1]:
			block("GateWall%d" % side, Vector3(side * 2.2, 5.5, .6), Vector3(.6, 5.5, 1.8), 4, assembly)
	elif section == 3 and step in [1, 3, 5]:
		block("InnerWall", Vector3(-2.2, 5, 0), Vector3(.65, 5, 4.4), 4, assembly)
	elif section == 4 and step in [0, 3, 5]:
		block("OuterFin", Vector3(2, 4.5, 0), Vector3(.6, 4.5, 3), 4, assembly)
	elif section == 5 and step in [1, 4]:
		block("OffsetPillar", Vector3(-1.9, 5.8, .8), Vector3(1, 5.8, 1.2), 4, assembly)

func _initialize() -> void:
	course = Node3D.new()
	course.name = "BhopCircuit"
	course.set_script(Map)
	course.fall_height = -7.0
	coastal_materials()
	route = Node3D.new()
	route.name = "Route"
	attach(route, course)
	var spawn := Marker3D.new()
	spawn.name = "Spawn"
	spawn.position = Vector3(0, 0.02, 1)
	attach(spawn, course)
	block("Start", Vector3.ZERO, Vector3(12, 1, 12), 2, course)
	mark("Start", Vector3(0, 0, -3.8), route)
	var point := Vector3(0, 0, -3.8)
	var fork_entry := Vector3.ZERO
	for section in 6:
		var group := Node3D.new()
		group.name = ["Rhythm", "TowerClimb", "WallSlalom", "Spiral", "BrokenDescent", "PrecisionFinale"][section]
		attach(group, course)
		var entry := point
		if section == 2:
			fork_entry = entry
		for step in 8:
			var index := step + 1
			var previous := point
			var kind := "disc"
			var stretch := Vector2.ONE
			var yaw := 0.0
			match section:
				0:
					var offsets := [Vector3(0,0,-5.7), Vector3(2.3,.4,-4.8), Vector3(-1.4,-.4,-6.6), Vector3(-3.3,.7,-4.4), Vector3(1.6,-.7,-6.8), Vector3(3.1,.6,-5), Vector3(-1.5,-.6,-6.8), Vector3(0,0,-5.5)]
					point += offsets[step]
					kind = ["disc", "L", "diamond", "cross", "ramp", "triangle", "T", "disc"][step]
				1:
					var offsets := [Vector3(.6,1,-4), Vector3(1.6,1.1,-4), Vector3(2.6,.85,-3.6), Vector3(3.6,1.15,-2.6), Vector3(4.1,1,-2), Vector3(4.4,.9,-1), Vector3(4.5,1.1,-.5), Vector3(5.7,0,0)]
					point += offsets[step]
					kind = ["L", "disc", "T", "diamond", "L", "triangle", "disc", "T"][step]
				2:
					var advances := [5.3,4.6,5.6,5.2,5.6,6.0,5.2,6.5]
					point.x += advances[step]
					point.y = entry.y + [0.0,-.6,.2,-.3,.6,0,.7,0][step]
					point.z = entry.z + [1.8,-.6,1.3,-.7,1.6,-.5,1.1,0][step]
					kind = ["fork", "beam", "fork", "L", "fork", "diamond", "fork", "T"][step]
				3:
					var angle := -PI * 0.5 + PI * index / 8.0
					point = entry + Vector3(cos(angle) * 14, [1.0,1.9,2.8,3.7,3.1,2.2,1.0,0.0][step], 14 + sin(angle) * 14)
					kind = ["disc", "L", "diamond", "fork", "T", "L", "triangle", "disc"][step]
				4:
					var offsets := [Vector3(-6.8,-1.8,-2), Vector3(-7.8,-1.6,1), Vector3(-4.4,.9,2), Vector3(-7.7,-2,-1), Vector3(-7.2,-1.7,-2), Vector3(-4.5,.9,1), Vector3(-7.3,-1.8,1), Vector3(-6.5,-.9,0)]
					point += offsets[step]
					kind = ["cross", "ramp", "T", "beam", "diamond", "L", "triangle", "disc"][step]
				5:
					var offsets := [Vector3(-1.8,.8,5), Vector3(2.8,.8,4.6), Vector3(-2.5,-1.1,7.2), Vector3(1.3,.9,5), Vector3(2,-1.3,7.1), Vector3(-3,.9,4.8), Vector3(1.2,-1,7), Vector3(0,0,6.2)]
					point += offsets[step]
					kind = ["beam", "L", "disc", "triangle", "fork", "ramp", "diamond", "disc"][step]
					stretch = Vector2(.8, .9)
			yaw = atan2(-(point - previous).x, -(point - previous).z)
			var label := "S%dJump%d" % [section + 1, index]
			var color := section % 2
			var checkpoint := section in [1, 3] and index == 8
			if index == 8:
				label = "Finish" if section == 5 else "Landing%d" % (section + 1)
				color = 3 if section == 5 else 2
				yaw = -PI * 0.5 if section == 1 else (PI * 0.5 if section == 3 else 0.0)
				block(label, point, Vector3(7, 1.2, 7), color, group, yaw, checkpoint)
			else:
				var depth := snappedf(maxf(2, point.y + 3), .1) if section in [1, 3] else 2.0
				var assembly := structure(label, point, kind, color, group, yaw, depth, stretch)
				obstacles(assembly, section, step)
			mark(label, point, route)
	# Six hops instead of eight: smaller landings beside the slalom.
	var shortcut := Node3D.new()
	shortcut.name = "Shortcut"
	attach(shortcut, course)
	var inner := Node3D.new()
	inner.name = "InnerRoute"
	attach(inner, course)
	for index in range(1, 6):
		var top := fork_entry + Vector3(44.0 * index / 6.0, 0, -2.8)
		structure("Shortcut%d" % index, top, ["disc", "diamond", "beam", "triangle", "disc"][index - 1], 3, shortcut, -PI * .5, 2, Vector2(.7,.7))
		mark("Shortcut%d" % index, top, inner)
	var points: Array[Vector3] = []
	for marker: Node3D in route.get_children():
		points.append(marker.position)
	for marker: Node3D in inner.get_children():
		points.append(marker.position)
	var scenery := Coast.new().build(points,finishes[0],finishes[4],course)
	preload("res://tools/coastal_shadows.gd").group_piers(course)
	attach(scenery,course)
	own_children(scenery)
	var environment := WorldEnvironment.new()
	environment.name = "WorldEnvironment"
	var settings := Environment.new()
	settings.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = preload("res://scenes/minigames/kangaroo/maps/coast/sky.gdshader")
	sky_material.set_shader_parameter("clouds",preload("res://assets/kangaroo/outback_clouds.res"))
	sky.sky_material = sky_material
	settings.sky = sky
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("b8cced")
	settings.ambient_light_energy = 0.405
	settings.ambient_light_sky_contribution = 0.0
	settings.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	settings.fog_enabled = true
	settings.fog_density = .0011
	settings.fog_light_color = Color("9fc8ed")
	settings.fog_sky_affect = .018
	environment.environment = settings
	attach(environment, course)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	# Light the cliff faces from offshore and cast shadows across the jump line.
	sun.rotation_degrees = Vector3(-24, 116, 0)
	sun.light_color = Color("ffd096")
	sun.light_energy = 0.79
	sun.directional_shadow_max_distance = 145.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_blur = 2.6
	sun.shadow_opacity = .89
	sun.light_specular = .48
	sun.shadow_enabled = true
	attach(sun, course)
	var bounce := DirectionalLight3D.new()
	bounce.name = "SandBounce"
	bounce.rotation_degrees = Vector3(19,-39,0)
	bounce.light_color = Color("ffdaac")
	bounce.light_energy = .21
	bounce.light_specular = 0.
	bounce.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	attach(bounce,course)
	# Local +Z points toward the source, opposite the light's emitted -Z rays.
	var sun_direction := sun.basis.z.normalized()
	sky_material.set_shader_parameter("sun_direction",sun_direction)
	var ocean: MeshInstance3D = course.get_node("AustralianCoast/Ocean")
	ocean.material_override.set_shader_parameter("sun_direction",sun_direction)
	var packed := PackedScene.new()
	assert(packed.pack(course) == OK)
	var directory := "res://scenes/minigames/kangaroo/maps/"
	assert(ResourceSaver.save(packed,directory+"bhop_circuit.scn",ResourceSaver.FLAG_COMPRESS) == OK)
	# Keep the public scene path and an editor-openable wrapper for existing callers.
	var wrapper := FileAccess.open(directory+"bhop_circuit.tscn",FileAccess.WRITE)
	wrapper.store_string('[gd_scene load_steps=2 format=3]\n\n[ext_resource type="PackedScene" path="res://scenes/minigames/kangaroo/maps/bhop_circuit.scn" id="1"]\n\n[node name="BhopCircuit" instance=ExtResource("1")]\n')
	wrapper.close()
	print("Saved Bhop Circuit: 48 main hops, 6 shortcut hops, 2 checkpoints")
	course.free()
	quit()
