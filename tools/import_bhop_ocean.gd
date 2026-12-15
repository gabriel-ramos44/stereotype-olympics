extends SceneTree

var data: PackedByteArray
var lumps: Array[PackedByteArray] = []
const SCALE := 0.0254

func point(v: Vector3) -> Vector3:
	return Vector3(v.x, v.z, -v.y) * SCALE

func vec(bytes: PackedByteArray, offset: int) -> Vector3:
	return Vector3(bytes.decode_float(offset), bytes.decode_float(offset + 4), bytes.decode_float(offset + 8))

func _initialize() -> void:
	data = FileAccess.get_file_as_bytes("res://assets/cs_source_maps/bhop_ocean/bhop_ocean.bsp")
	assert(data.slice(0, 4).get_string_from_ascii() == "VBSP")
	print("BSP version: ", data.decode_s32(4))
	for i in 64:
		var offset := data.decode_s32(8 + i * 16)
		lumps.append(data.slice(offset, offset + data.decode_s32(12 + i * 16)))
	var root := Node3D.new()
	root.name = "OceanStructure"
	var geometry := SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := lumps[7]
	var excluded_faces: Dictionary = {}
	var entity_blocks := RegEx.new()
	entity_blocks.compile('(?s)\\{([^}]+)\\}')
	var model_pattern := RegEx.new()
	model_pattern.compile('"model"\\s+"\\*([0-9]+)"')
	for block in entity_blocks.search_all(lumps[0].get_string_from_ascii()):
		if '"trigger_' in block.get_string():
			var model_match = model_pattern.search(block.get_string())
			if model_match != null:
				var model := int(model_match.get_string(1)) * 48
				var first_face := lumps[14].decode_s32(model + 40)
				var face_count := lumps[14].decode_s32(model + 44)
				for face in range(first_face, first_face + face_count):
					excluded_faces[face] = true
	var triangle_count := 0
	for i in faces.size() / 56:
		if excluded_faces.has(i):
			continue
		var base := i * 56
		var first := faces.decode_s32(base + 4)
		var count := faces.decode_u16(base + 8)
		var info := faces.decode_s16(base + 10)
		var plane_index := faces.decode_u16(base)
		var normal := point(vec(lumps[1], plane_index * 20)).normalized()
		if faces[base + 2] != 0:
			normal = -normal
		geometry.set_normal(normal)
		var shade := 0.6 + 0.4 * maxf(normal.dot(Vector3(0.4, 1, 0.3).normalized()), 0)
		if info >= 0 and lumps[6].decode_s32(info * 72 + 64) & (4 | 128):
			continue # sky and nodraw; collision comes from brushes, not surfaces.
		var polygon: Array[Vector3] = []
		for edge_index in count:
			var edge := lumps[13].decode_s32((first + edge_index) * 4)
			var vertex := lumps[12].decode_u16(absi(edge) * 4 + (0 if edge >= 0 else 2))
			polygon.append(point(vec(lumps[3], vertex * 12)))
		var bounds := AABB(polygon[0], Vector3.ZERO)
		for vertex in polygon:
			bounds = bounds.expand(vertex)
		var color := Color("47799b") # Walls and vertical block faces.
		if normal.y > 0.65:
			color = Color("8bb8b5") if bounds.size.x * bounds.size.z > 16.0 else Color("f2b75c")
		elif normal.y < -0.65:
			color = Color("36586b")
		geometry.set_color(Color(color.r * shade, color.g * shade, color.b * shade))
		for t in range(1, count - 1):
			for vertex in [polygon[0], polygon[t + 1], polygon[t]]:
				geometry.add_vertex(vertex)
			triangle_count += 1
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.roughness = 0.95
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	geometry.set_material(material)
	var mesh := MeshInstance3D.new()
	mesh.name = "Structure"
	mesh.mesh = geometry.commit()
	root.add_child(mesh)
	mesh.owner = root
	var body := StaticBody3D.new()
	body.name = "SolidBrushes"
	root.add_child(body)
	body.owner = root
	var solid_count := 0
	for i in lumps[18].size() / 12:
		var first := lumps[18].decode_s32(i * 12)
		var count := lumps[18].decode_s32(i * 12 + 4)
		var contents := lumps[18].decode_s32(i * 12 + 8)
		if not contents & (1 | 65536):
			continue
		var planes: Array[Plane] = []
		for side in count:
			var plane_index := lumps[19].decode_u16((first + side) * 8)
			planes.append(Plane(vec(lumps[1], plane_index * 20), lumps[1].decode_float(plane_index * 20 + 12)))
		var points := PackedVector3Array()
		for a in planes.size():
			for b in range(a + 1, planes.size()):
				for c in range(b + 1, planes.size()):
					var hit = planes[a].intersect_3(planes[b], planes[c])
					if hit == null:
						continue
					var inside := true
					for plane in planes:
						if plane.distance_to(hit) > 0.05:
							inside = false
							break
					if inside:
						points.append(point(hit))
		if points.size() < 4:
			continue
		var collision := CollisionShape3D.new()
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		collision.shape = shape
		body.add_child(collision)
		collision.owner = root
		solid_count += 1
	var entities := lumps[0].get_string_from_ascii()
	var blocks := RegEx.new()
	blocks.compile('(?s)\\{([^}]+)\\}')
	var origin_pattern := RegEx.new()
	origin_pattern.compile('"origin"\\s+"([^"]+)"')
	for block in blocks.search_all(entities):
		if '"targetname" "tele_"' in block.get_string() and '"info_teleport_destination"' in block.get_string():
			var match_origin = origin_pattern.search(block.get_string())
			var parts := match_origin.get_string(1).split(" ", false)
			var start := Marker3D.new()
			start.name = "TestStart"
			root.add_child(start)
			start.position = point(Vector3(float(parts[0]), float(parts[1]), float(parts[2]))) + Vector3.UP * 0.05
			start.owner = root
			break
	for block in blocks.search_all(entities):
		if '"info_player_terrorist"' in block.get_string() or '"info_player_counterterrorist"' in block.get_string() or '"info_player_start"' in block.get_string():
			var origin = origin_pattern.search(block.get_string())
			if origin != null:
				var parts := origin.get_string(1).split(" ", false)
				var spawn := Marker3D.new()
				spawn.name = "SourceSpawn"
				root.add_child(spawn)
				spawn.position = point(Vector3(float(parts[0]), float(parts[1]), float(parts[2]))) + Vector3.UP * 0.05
				spawn.owner = root
				break
	DirAccess.make_dir_recursive_absolute("res://scenes/environment/bhop_ocean")
	var packed := PackedScene.new()
	packed.pack(root)
	assert(ResourceSaver.save(packed, "res://scenes/environment/bhop_ocean/structure.tscn") == OK)
	print("Imported triangles: ", triangle_count, " solid brushes: ", solid_count)
	root.free()
	quit()
