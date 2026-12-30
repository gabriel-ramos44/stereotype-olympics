extends SceneTree
## Original course, authored from independent platform dimensions and headings.
## Generated nodes remain editable in the saved Godot scene.
var course: Node3D
var route: Node3D
const Details = preload("res://tools/courtyard_mesh.gd")
const MINERAL = preload("res://assets/environment/india_wear.res")
var decks := {}
var side_material: ShaderMaterial

var timber := BoxMesh.new()
var wood := material(Color("81573b"))
var trail_paint := material(Color("e7c371"))
var shape_cache: Dictionary = {}
var mesh_cache: Dictionary = {}

func material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.95
	result.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return result

func attach(node: Node, parent: Node) -> void:
	parent.add_child(node)
	node.owner = course

func own_children(node: Node) -> void:
	for child in node.get_children():
		child.owner = course
		own_children(child)

func sandstone(size: Vector3) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var x := size.x * .5
	var z := size.z * .5
	var bevel := minf(.42,minf(x,z)*.52)
	var rim: Array[Vector2] = []
	for corner in 4:
		var center := Vector2(x-bevel,z-bevel)*Vector2.RIGHT.rotated(PI*.25+corner*PI*.5).sign()
		for k in 6:
			rim.append(center+Vector2.RIGHT.rotated((corner+k/5.0)*PI*.5)*bevel)
	var rings: Array[PackedVector3Array] = []
	var levels := [0.,.035,.12,.18,.21]
	for j in range(1,ceili(size.y/.38)):
		levels.append(.38*j)
		levels.append(.38*j+.045)
	levels.append(size.y)
	# Below the playable ledge, taper the formation into the valley floor.
	# Skip the timber decks, which use piles instead.
	if size.x < 6.0:
		for j in 7:
			levels.append(size.y+.24+j*1.9)
	for layer in levels.size():
		var ring := PackedVector3Array()
		for i in rim.size():
			var point := rim[i]
			var depth: float = levels[layer]
			var erosion := sin(i*2.7+depth*3.4+size.x)
			var inset := .02*erosion+.048*depth/size.y
			if layer < 5:
				inset = [.079,.025,0.,.008,.038][layer]+.012*erosion
			elif layer%2 == 1:
				inset += .047
			if depth > size.y:
				var t := (depth-size.y)/11.64
				inset = minf(x,z)*(.19+.11*sin(t*PI*1.6)+.052*erosion)
			ring.append(Vector3(point.x*(1.-inset/x),size.y*.5-depth,point.y*(1.-inset/z)))
		rings.append(ring)
	for i in rim.size():
		var j := (i+1)%rim.size()
		for layer in rings.size()-1:
			for vertex in [rings[layer][i], rings[layer+1][i], rings[layer+1][j],
					rings[layer][i], rings[layer+1][j], rings[layer][j]]:
				surface.set_uv(Vector2(size.y*.5-vertex.y,0))
				surface.add_vertex(vertex)
	surface.generate_normals()
	surface.index()
	var result := surface.commit()
	surface.clear()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rim.size():
		for vertex in [Vector3.UP * size.y * .5, rings[0][i], rings[0][(i+1)%rim.size()]]:
			surface.set_uv(Vector2.ZERO)
			surface.set_normal(Vector3.UP)
			surface.add_vertex(vertex)
	surface.index()
	surface.commit(result)
	return result

func timber_piece(parent: Node3D, base: Vector3, dimensions: Vector3, finish: Material) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = timber
	piece.material_override = finish
	piece.position = base
	piece.scale = dimensions
	attach(piece, parent)

func platform(label: String, top: Vector3, size: Vector3, rest := false, mark := true, yaw := 0.0) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = top - Vector3.UP * size.y * 0.5
	body.rotation.y = yaw
	if label == "Landing3":
		body.set_script(preload("res://scripts/minigames/kangaroo/maps/kangaroo_checkpoint.gd"))
		body.respawn_offset = Vector3(0, size.y * 0.5 + 0.02, 0)
		body.respawn_yaw = -PI * 0.5
	attach(body, course)
	if not shape_cache.has(size):
		var shape := BoxShape3D.new()
		shape.size = size
		shape_cache[size] = shape
		mesh_cache[size] = sandstone(size)
	var collision := CollisionShape3D.new()
	collision.shape = shape_cache[size]
	attach(collision, body)
	var mesh := MeshInstance3D.new()
	mesh.mesh = mesh_cache[size]
	mesh.material_override = side_material
	attach(mesh, body)
	if rest:
		body.add_to_group("outback_timber",true)
		mesh.position.y = -.14
		var deck := MeshInstance3D.new()
		deck.position.y = size.y*.5
		if not decks.has(size):
			decks[size] = build_deck(size,label == "Start")
		deck.mesh = decks[size]
		attach(deck,body)
	if label == "Landing3":
		var foot := Vector3(0,size.y*.5,-size.z*.5-.14)
		timber_piece(body, foot + Vector3.UP*.9, Vector3(.23,2.4,.23), wood)
		timber_piece(body, foot + Vector3.UP*1.86, Vector3(.25,.18,.25), trail_paint)
		timber_piece(body, foot + Vector3.UP*1.55, Vector3(.25,.12,.25), trail_paint)
	if not mark:
		return
	var marker := Marker3D.new()
	marker.name = label
	marker.position = top + Vector3.UP * 0.02
	attach(marker, route)

func obstacle(label: String, top: Vector3, section: int, step: int) -> void:
	match section:
		0:
			# Crosses and rotated beams have broad ends and narrow central paths.
			var yaw := deg_to_rad(25.0 if step % 2 else -25.0)
			platform(label, top, Vector3(2.3, 2.8, 4.2), false, true, yaw)
			platform(label + "Arm", top, Vector3(4.6, 2.8, 1.8), false, false, yaw)
		1:
			# Split rock terraces: an L-shaped shelf with a raised outer rock face.
			platform(label, top, Vector3(3.7, 3.8, 3.1))
			platform(label + "Shelf", top + Vector3(1.5,0,.8), Vector3(2,3.8,1.5), false, false)
			platform(label + "Face", top + Vector3(4.2,3.2,1.2), Vector3(.65,6,2), false, false)
		2:
			# Narrow-neck T junctions offer two takeoff edges.
			platform(label, top, Vector3(3,2.8,2.4))
			platform(label + "Stem", top + Vector3(0,0,1.7), Vector3(1.8,2.8,2), false, false)
		3:
			# Open U gates aligned with travel, with room above the mounted rider.
			platform(label, top, Vector3(2.5,2.6,4.1))
			for side in [-1,1]:
				platform(label + "Gate%d" % side, top + Vector3(0,3.6,side * 2.35), Vector3(2.5,6.2,.6), false, false)
		4:
			# Paired ledges form broken bridges with alternating outside fins.
			platform(label, top, Vector3(3.2,3.4,2.8))
			platform(label + "Wing", top + Vector3(0,0,2), Vector3(1.8,3.4,1.8), false, false)
			platform(label + "Fin", top + Vector3(0,2.8,3.2), Vector3(2,5,.6), false, false)

func _initialize() -> void:
	# The dummy renderer discards MultiMesh instance buffers on serialization.
	if RenderingServer.get_rendering_device() == null and DisplayServer.get_name() == "headless":
		push_error("Build Outback with the graphical Godot binary without --headless to preserve spinifex transforms.")
		quit(1)
		return
	course = Node3D.new()
	course.name = "KangarooCourse"
	route = Node3D.new()
	route.name = "Route"
	attach(route, course)
	side_material = ShaderMaterial.new()
	side_material.shader = preload("res://scenes/minigames/kangaroo/maps/outback/sandstone.gdshader")
	side_material.set_shader_parameter("mineral",MINERAL)
	platform("Start", Vector3.ZERO, Vector3(12, 1, 12), true)
	route.get_node("Start").position.z = -3.8
	var spawn := Marker3D.new()
	spawn.name = "Spawn"
	spawn.position = Vector3(0, 0.02, 2)
	attach(spawn, course)
	# Each entry describes an offset from the last landing, in course coordinates.
	var sections := [
		# Offset transverse beams, alternating quick hops and open gaps.
		[Vector3(0,0,-5.2), Vector3(1.4,0,-4.8), Vector3(2,0,-6), Vector3(-1,0,-5),
			Vector3(-2.4,0,-5.5), Vector3(-1,0,-6.3), Vector3(1,0,-5), Vector3(0,0,-6)],
		# Climb three terraces, cross the crest, then descend in longer bounds.
		[Vector3(0,.55,-5.2), Vector3(1,.55,-5.5), Vector3(2,.55,-5.3), Vector3(3,.35,-5),
			Vector3(4,0,-4.6), Vector3(4.8,-.6,-4), Vector3(5.5,-.7,-3), Vector3(6,-.7,-2)],
		# Sweep around the outside of the fork. The inner line saves two landings.
		[Vector3(4,0,-4), Vector3(5,0,-3), Vector3(5,0,-1), Vector3(5.5,0,0),
			Vector3(5,0,1), Vector3(5,0,3), Vector3(4,0,4), Vector3(6,0,0)],
		# Thread alternating isolated ledges on either side of a central gap.
		[Vector3(5,0,1.5), Vector3(5,.25,3), Vector3(5.6,0,-3), Vector3(6,-.25,-3),
			Vector3(5.5,0,3), Vector3(5.8,.3,3), Vector3(5.7,-.3,-3), Vector3(6,0,-1)],
		# Carry speed across broken spans, then drop onto the finish deck.
		[Vector3(5,.4,-2), Vector3(5.5,.45,-2.5), Vector3(6.5,0,-2), Vector3(5.3,.45,-2.5),
			Vector3(6.1,0,-3), Vector3(6,-.5,-3.5), Vector3(5.6,-.4,-4.2), Vector3(5.5,-.4,-4.0)]
	]
	var position := Vector3(0, 0, -3.8)
	for section in sections.size():
		var entry := position
		for step in sections[section].size():
			position += Vector3(sections[section][step])
			if step == 7:
				platform("Finish" if section == 4 else "Landing%d" % [section + 1], position, Vector3(6, 1.2, 6), true)
			else:
				obstacle("Section%dJump%d" % [section + 1, step + 1], position, section, step)
		if section == 2:
			var main_route := route
			route = Node3D.new()
			route.name = "InnerRoute"
			attach(route, course)
			for index in 5:
				platform("Inner%d" % [index + 1], entry + Vector3(6.8 * (index + 1), 0, 3.5), Vector3(2.4, 1.2, 2.4))
			route = main_route
	var points: Array[Vector3] = []
	for marker: Node3D in route.get_children():
		points.append(marker.position)
	for marker: Node3D in course.get_node("InnerRoute").get_children():
		points.append(marker.position)
	var scenery := preload("res://tools/kangaroo_outback.gd").build(points)
	if not is_instance_valid(scenery) or scenery.get_child_count() == 0:
		push_error("Missing Outback scenery. Keeping the previous course.")
		course.free()
		quit(1)
		return
	var rocks: Array[MeshInstance3D] = []
	for part: MeshInstance3D in course.find_children("*","MeshInstance3D",true,false):
		if part.material_override == side_material: rocks.append(part)
	preload("res://tools/outback_batches.gd").group(course,rocks,36.)
	attach(scenery, course)
	own_children(scenery)
	var packed := PackedScene.new()
	packed.pack(course)
	assert(ResourceSaver.save(packed, "res://scenes/minigames/kangaroo/maps/outback/geometry.tscn") == OK)
	print("Original course saved, ", route.get_child_count(), " landing markers")
	course.free()
	quit()

func build_deck(size: Vector3, start: bool) -> ArrayMesh:
	var g := Details.new()
	var count := roundi(size.x/.4)
	var half := size.z*.5
	var wood_finish := Details.Finish.WOOD
	for sx in [-1,1]:
		for sz in [-1,1]:
			g.drum(Vector3(sx*(size.x*.5-.48),-7,sz*(half-.48)),.29,13.5,Color("78452b"),10,1.34,wood_finish)
	g.box(Vector3(0,-.122,0),Vector3(size.x,.047,size.z),Color("512b19"))
	for i in count:
		var x := (i+.5)*.4-size.x*.5
		var tone := Color("9d562d").lerp(Color("d28a4d"),fposmod(i*.618,1.))
		g.box(Vector3(x,-.06,0),Vector3(.393,.12,size.z),tone,.012,wood_finish)
		for j in range(-int(half)+1,int(half),2):
			g.drum(Vector3(x,.002,j*.99),.022,.009,Color("624739"),8,1.,Details.Finish.IRON)
	if start:
		for side in [-1,1]:
			var base := Vector3(side*4.7,0,-5.74)
			g.drum(base+Vector3.UP*.55,.112,1.1,Color("ab6637"),12,1.15,wood_finish)
			for j in 4:
				g.drum(base+Vector3.UP*(.34+j*.035),.144,.032,Color("dfaf69"))
			var a := base+Vector3.UP*.97
			var b := base+Vector3.UP*.52
			var c := base+Vector3(side*.87,.62,.14)
			var tint := Color("12b3a7") if side < 0 else Color("fb5643")
			var fold := a.lerp(c,.44)+Vector3.BACK*.072
			g.face(a,b,fold,fold,tint)
			g.face(fold,b,c,c,tint.darkened(.12))
	var result := g.mesh()
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://scenes/minigames/kangaroo/maps/outback/deck.gdshader")
	finish.set_shader_parameter("mineral",MINERAL)
	finish.set_shader_parameter("starting_line",start)
	result.surface_set_material(0,finish)
	return result
