# Rebuilds the editable scenery and static collision. Run with Godot --headless --script tools/build_courtyard_art.gd.
extends SceneTree
const KENNEY := "res://assets/kenney_modular-buildings/Models/GLB format/"
const PROPS := "res://assets/Street Props pack(PH)/Street Props pack(PH)/"
var art := Node3D.new()
var surfaces: Dictionary = {}
var boxes: Dictionary = {}
var palette: Image
const SAND := Color("d6ae76")
const CREAM := Color("ebc995")
const CLAY := Color("b87552")
const WOOD := Color("644c40")
const TEAL := Color("547e7b")
func surface(color: Color) -> StandardMaterial3D:
	if not surfaces.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.94
		surfaces[color] = mat
	return surfaces[color]
func attach(node: Node, parent: Node) -> void:
	parent.add_child(node)
	node.owner = art
func box(parent: Node3D, label: String, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.position = at
	if not boxes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		boxes[size] = mesh
	node.mesh = boxes[size]
	node.material_override = surface(color)
	attach(node, parent)
	return node
func model(parent: Node3D, path: String, at: Vector3, height: float, color: Color = Color.TRANSPARENT) -> Node3D:
	var resource = load(path)
	var node := Node3D.new()
	node.name = path.get_file().get_basename().validate_node_name()
	node.position = at
	attach(node, parent)
	var meshes: Array[MeshInstance3D] = []
	var imported: Node3D
	if resource is PackedScene:
		imported = resource.instantiate()
		for source in imported.find_children("*", "MeshInstance3D", true, false):
			var mesh := MeshInstance3D.new()
			mesh.mesh = source.mesh
			var local: Transform3D = source.transform
			var ancestor = source.get_parent()
			while ancestor != imported:
				local = ancestor.transform * local
				ancestor = ancestor.get_parent()
			mesh.transform = local
			mesh.material_override = source.material_override
			attach(mesh, node)
			meshes.append(mesh)
		imported.free()
	else:
		var mesh := MeshInstance3D.new()
		mesh.mesh = resource
		attach(mesh, node)
		meshes.append(mesh)
	var bounds := AABB()
	var first := true
	for mesh in meshes:
		var extent: AABB = mesh.transform * mesh.get_aabb()
		bounds = extent if first else bounds.merge(extent)
		first = false
	var factor := height / bounds.size.y
	var offset := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
	for mesh in meshes:
		mesh.position = (mesh.position - offset) * factor
		mesh.scale *= factor
		if color.a > 0:
			mesh.material_override = surface(color)
	if path.get_file().begins_with("building-") and not path.get_file().begins_with("building-sample"):
		opening_details(node)
	if path.begins_with(PROPS):
		prop_collision(node, path.get_file())
	elif path.get_file().begins_with("building-sample" ):
		architecture_collision(node)
	return node
func opening_details(node: Node3D) -> void:
	# Build-time only: recover the blue opening faces from the original palette/UVs.
	# Connected planar triangles define each opening, keeping details aligned across modules.
	var openings: Array[Dictionary] = []
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		for surface_index in mesh.mesh.get_surface_count():
			var arrays = mesh.mesh.surface_get_arrays(surface_index)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				for i in vertices.size(): indices.append(i)
			for triangle in range(0, indices.size(), 3):
				var i := indices[triangle]
				var color := palette.get_pixel(clampi(int(uv[i].x * palette.get_width()), 0, palette.get_width()-1), clampi(int(uv[i].y * palette.get_height()), 0, palette.get_height()-1))
				if not (color.b > color.r * 1.15 and color.b > color.g * 1.05):
					continue
				var normal: Vector3 = (mesh.transform.basis * arrays[Mesh.ARRAY_NORMAL][i]).normalized()
				if absf(normal.y) > 0.1: continue
				var facing := Vector3(roundf(normal.x), 0, roundf(normal.z))
				var bounds := AABB(mesh.transform * vertices[i], Vector3.ZERO)
				for j in range(1, 3): bounds = bounds.expand(mesh.transform * vertices[indices[triangle+j]])
				openings.append({"bounds": bounds, "normal": facing})
	var merged := true
	while merged:
		merged = false
		for i in openings.size():
			for j in range(i+1, openings.size()):
				if openings[i].normal == openings[j].normal and openings[i].bounds.grow(0.002).intersects(openings[j].bounds.grow(0.002)):
					openings[i].bounds = openings[i].bounds.merge(openings[j].bounds)
					openings.remove_at(j)
					merged = true
					break
			if merged: break
	for opening in openings:
		var bounds: AABB = opening.bounds
		var normal: Vector3 = opening.normal
		var width := maxf(bounds.size.x, bounds.size.z)
		if width < 0.1 or bounds.size.y < 0.2: continue
		var door := node.position.y < 0.01 and bounds.position.y < 0.04
		var name := "door-brown" if door else "window-brown"
		# Tall round openings use the matching curved frame; keep their blue pane intact.
		if not door and ("round" in str(node.name)):
			name = "window-brown-round-top"
		elif not door and width > bounds.size.y * 1.25:
			name = "window-brown-wide"
		var center := bounds.get_center()
		center.y = bounds.position.y - 0.025
		center += normal * 0.035
		var trim := model(node, KENNEY + name + ".glb", center, bounds.size.y + 0.05)
		trim.rotation.y = atan2(normal.x, normal.z)
		var extent := AABB()
		var first := true
		for mesh in trim.find_children("*", "MeshInstance3D", true, false):
			var local: AABB = mesh.transform * mesh.get_aabb()
			extent = local if first else extent.merge(local)
			first = false
		trim.scale.x = (width + 0.07) / extent.size.x
		if name == "window-brown-round-top": trim.scale.x *= 1.18
func architecture_collision(node: Node3D) -> void:
	# Static low-poly architecture: retain openings, balconies and roof silhouettes.
	var body := StaticBody3D.new()
	body.name = "ArchitectureCollision"
	attach(body, node)
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var shape := CollisionShape3D.new()
		shape.shape = mesh.mesh.create_trimesh_shape()
		var relative: Transform3D = mesh.transform
		var ancestor = mesh.get_parent()
		while ancestor != node:
			relative = ancestor.transform * relative
			ancestor = ancestor.get_parent()
		shape.transform = relative
		attach(shape, body)
func prop_collision(node: Node3D, asset: String) -> void:
	var bounds := AABB()
	var first := true
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var extent: AABB = mesh.transform * mesh.get_aabb()
		bounds = extent if first else bounds.merge(extent)
		first = false
	var body := StaticBody3D.new()
	body.name = "PropCollision"
	attach(body, node)
	var collider := CollisionShape3D.new()
	collider.position = bounds.get_center()
	if asset == "wire pole.obj":
		# Measure only the lower trunk; the crossarm must not widen the walk blocker.
		var trunk := AABB()
		var found := false
		for mesh in node.find_children("*", "MeshInstance3D", true, false):
			for index in mesh.mesh.get_surface_count():
				for vertex in mesh.mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]:
					var point: Vector3 = mesh.transform * vertex
					if point.y > bounds.position.y + bounds.size.y * 0.55:
						continue
					if not found:
						trunk = AABB(point, Vector3.ZERO)
						found = true
					else:
						trunk = trunk.expand(point)
		var cylinder := CylinderShape3D.new()
		cylinder.radius = maxf(trunk.size.x, trunk.size.z) / 2
		cylinder.height = bounds.size.y
		collider.position.x = trunk.get_center().x
		collider.position.z = trunk.get_center().z
		collider.shape = cylinder
	elif asset in ["barrel.obj", "flower pot.obj"]:
		var cylinder := CylinderShape3D.new()
		cylinder.radius = maxf(bounds.size.x, bounds.size.z) / 2
		cylinder.height = bounds.size.y
		collider.shape = cylinder
	else:
		var shape := BoxShape3D.new()
		shape.size = bounds.size
		collider.shape = shape
	attach(collider, body)
func facade(at: Vector3, width: float, _height: float, angle: float, _color: Color, index: int) -> void:
	var house := Node3D.new()
	house.name = "Facade%02d" % index
	house.position = at
	house.rotation.y = angle
	attach(house, art)
	# Use the complete modules, including recessed glazing, sills and architectural trim.
	var ground := ["building-door-window", "building-window-door-window-round", "building-edges-door", "building-door-window-narrow"]
	var upper := ["building-window-balcony", "building-windows-round", "building-window-awnings", "building-windows-sills", "building-window-wide-sill", "building-windows-high-top-round"]
	var floors: int = [2, 3, 1, 2, 3, 2, 1][index % 7]
	var floor_height := 2.8
	# Inset solid masonry closes the 10 cm module seams without covering glazing.
	# Extending the real building volume behind its roof blocks views into empty space
	# from crates/jumps. Pitch-matched widths meet instead of overlapping coplanar faces.
	var backing_height := floors * floor_height - 0.08 - index * 0.002
	box(house, "SeamReturn", Vector3(width / 2 + 0.05, backing_height / 2, -2.45), Vector3(0.1, backing_height, 4.6), CREAM.darkened(0.08))
	box(house, "RearMasonry", Vector3(0, backing_height / 2, -10.45), Vector3(width + 0.1, backing_height, 11.1), CREAM.darkened(0.08))
	for floor_index in floors:
		var piece: String = ground[index % ground.size()] if floor_index == 0 else upper[(index + floor_index * 2) % upper.size()]
		var module := model(house, KENNEY + piece + ".glb", Vector3(0, floor_index * floor_height, -2.45), floor_height)
		module.scale.x = width / (floor_height / 0.625)
	var roof_kind: String = ["roof-flat-top", "roof-flat-border-corner", "roof-flat-awning-a", "roof-flat-border-straight", "roof-flat-awning-c"][index % 5]
	var roof := model(house, KENNEY + roof_kind + ".glb", Vector3(0, floors * floor_height, -2.45), 0.952)
	roof.scale.x = width / 4.48
	if index % 4 == 1:
		# Recessed rooftop room creates a stepped silhouette instead of another identical floor.
		var room := model(house, KENNEY + "building-corner-window-top-round.glb", Vector3(width * 0.12, floors * floor_height + 0.35, -3.0), 1.65)
		room.scale.x = 0.85
		model(house, KENNEY + "roof-flat-top.glb", Vector3(width * 0.12, floors * floor_height + 2.0, -3.0), 0.55)
	if index % 3 == 0:
		model(house, KENNEY + "detail-ac-b.glb", Vector3(width * 0.33, 2.1, -0.08), 0.5)
func corner_building(at: Vector3, angle: float, index: int) -> void:
	var corner := Node3D.new()
	corner.name = "FacadeCorner%d" % index
	corner.position = at
	corner.rotation.y = angle
	attach(corner, art)
	var modules := ["building-corner-bottom", "building-corner-window-sill", "building-corner-window-top-round"]
	for floor_index in range(3):
		model(corner, KENNEY + modules[floor_index] + ".glb", Vector3(0, floor_index * 1.875, 0), 1.875)
	model(corner, KENNEY + "roof-flat-top.glb", Vector3(0, 5.625, 0), 0.64)
func cable(a: Vector3, b: Vector3) -> void:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(24):
		var t := float(i) / 24
		var u := float(i + 1) / 24
		var p := a.lerp(b, t) - Vector3.UP * sin(t * PI) * 0.6
		var q := a.lerp(b, u) - Vector3.UP * sin(u * PI) * 0.6
		var direction := (q - p).normalized()
		var side := direction.cross(Vector3.UP).normalized()
		var up := side.cross(direction).normalized()
		for j in range(6):
			var angle := TAU * j / 6.0
			var next := TAU * (j + 1) / 6.0
			var r := (side * cos(angle) + up * sin(angle)) * 0.027
			var v := (side * cos(next) + up * sin(next)) * 0.027
			for point in [p+r, q+r, p+v, p+v, q+r, q+v]:
				builder.add_vertex(point)
	builder.generate_normals()
	var node := MeshInstance3D.new()
	node.name = "UtilityCable"
	node.mesh = builder.commit()
	node.material_override = surface(Color("252c30"))
	attach(node, art)
func bake_facade(house: Node3D) -> void:
	# Bake static surfaces by material inside each facade, retaining per-building editing/culling.
	var batches := {}
	var materials_by_id := {}
	var meshes := house.find_children("*", "MeshInstance3D", true, false)
	for node in meshes:
		var transform: Transform3D = node.transform
		var ancestor = node.get_parent()
		while ancestor != house:
			transform = ancestor.transform * transform
			ancestor = ancestor.get_parent()
		for index in node.mesh.get_surface_count():
			var mat: Material = node.material_override if node.material_override else node.mesh.surface_get_material(index)
			var key: int = mat.get_instance_id() if mat else 0
			if not batches.has(key):
				var builder := SurfaceTool.new()
				builder.begin(Mesh.PRIMITIVE_TRIANGLES)
				batches[key] = builder
				materials_by_id[key] = mat
			batches[key].append_from(node.mesh, index, transform)
	for node in meshes:
		node.free()
	for child in house.get_children():
		child.free()
	for key in batches:
		var combined := MeshInstance3D.new()
		combined.name = "StaticSurface"
		combined.mesh = batches[key].commit()
		combined.material_override = materials_by_id[key]
		attach(combined, house)
func tank(at: Vector3) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.8
	mesh.bottom_radius = 0.8
	mesh.height = 1.65
	mesh.radial_segments = 16
	var node := MeshInstance3D.new()
	node.name = "RoofWaterTank"
	node.position = at
	node.mesh = mesh
	node.material_override = surface(Color("6d7772"))
	attach(node, art)
	for offset in [-0.57, 0.57]:
		var band := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.77
		ring.outer_radius = 0.84
		ring.rings = 16
		ring.ring_segments = 6
		band.mesh = ring
		band.position = at + Vector3.UP * offset
		band.material_override = surface(WOOD)
		attach(band, art)
func _initialize() -> void:
	palette = load(KENNEY + "Textures/colormap.png").get_image()
	if palette.is_compressed(): palette.decompress()
	art.name = "CourtyardArt"
	tank(Vector3(-10, 7.3, 18))
	tank(Vector3(10, 7.8, -18))
	var backdrop := preload("res://tools/build_city_backdrop.gd").new().build()
	attach(backdrop, art)
	for child in backdrop.get_children(): child.owner = art
	var hills := preload("res://tools/build_india_hills.gd").new().build()
	attach(hills, art)
	for child in hills.get_children(): child.owner = art
	# All large scenery sits beyond the original collision boundary.
	for i in range(7):
		var x := -15.0 + i * 5.0
		facade(Vector3(x, 0, -15.5), 4.9, [6.2, 8.5, 5.8, 9.3, 6.8, 8.0, 6.0][i], 0, SAND if i % 2 == 0 else CLAY, i)
		facade(Vector3(-x, 0, 15.5), 4.9, [7.8, 5.8, 8.6, 6.2, 9.0, 6.8, 7.2][i], PI, CREAM if i % 2 == 0 else SAND, i + 7)
	for i in range(5):
		facade(Vector3(-18.5, 0, -12 + i * 6), 5.9, 6.5 + (i % 3) * 1.3, PI / 2, SAND, i + 14)
		facade(Vector3(18.5, 0, 12 - i * 6), 5.9, 7.2 + (i % 2) * 1.7, -PI / 2, CLAY if i % 2 == 0 else CREAM, i + 19)
	# Visible corner volumes overlap the ends of both facade rows to close diagonal exits.
	var corner_index := 0
	for x in [-18.5, 18.5]:
		for z in [-15.5, 15.5]:
			corner_building(Vector3(x, 0, z), 0.0 if z < 0 else PI, corner_index)
			corner_index += 1
	for x in [-16.9, 16.9]:
		for z in [-12.5, 12.5]:
			model(art, PROPS + "wire pole.obj", Vector3(x, 0, z), 7.5, WOOD)
		cable(Vector3(x, 7.0, -12.5), Vector3(x, 7.0, 12.5))
	for z in [-12.5, 12.5]:
		for offset in [-0.28, 0.0, 0.28]:
			cable(Vector3(-16.9, 7.0, z + offset), Vector3(16.9, 7.0, z + offset))
	for z in [-15.1, 15.1]:
		for x in [-10.0, 10.0]:
			model(art, PROPS + "barrel.obj", Vector3(x, 0, z), 0.85, TEAL)
			model(art, PROPS + "flower pot.obj", Vector3(x + 1.0, 0, z), 0.5, CLAY)
			model(art, PROPS + "cardboard box.obj", Vector3(x - 0.8, 0, z), 0.52, SAND)
	# Flat paving accents have no collider and do not obstruct movement.
	for x in [-16.7, 16.7]:
		box(art, "PavingEdge", Vector3(x, 0.012, 0), Vector3(1.8, 0.02, 29.5), Color("bb9c78"))
	# Dress existing gameplay walls and covers without changing their collision envelopes.
	var layout = load("res://scenes/environment/courtyard_structure.tscn").instantiate()
	for body in layout.get_children():
		if not body is StaticBody3D or body.name == "Floor" or "Boundary" in body.name:
			continue
		var source: MeshInstance3D = body.get_node("Mesh")
		var size: Vector3 = source.mesh.size
		var group := Node3D.new()
		group.name = str(body.name) + "Dressing"
		group.transform = body.transform
		attach(group, art)
		if "Cover" in body.name:
			for z in [-1, 1]:
				for y in [-0.3, 0.3]:
					box(group, "CrateRail", Vector3(0, y, z * (size.z / 2 + 0.008)), Vector3(size.x, 0.12, 0.035), WOOD.lightened(0.14))
				for x in [-size.x * 0.43, 0, size.x * 0.43]:
					box(group, "CrateStile", Vector3(x, 0, z * (size.z / 2 + 0.025)), Vector3(0.1, 0.95, 0.035), WOOD)
		else:
			# Keep the coping top above the wall, not exactly coplanar with it.
			var cap_size := Vector3(size.x + 0.06, 0.18, size.z + 0.06)
			var cap_at := Vector3(0, size.y / 2 - 0.065, 0)
			var plinth_size := Vector3(size.x + 0.025, 0.3, size.z + 0.025)
			var plinth_at := Vector3(0, -size.y / 2 + 0.15, 0)
			if str(body.name).begins_with("NorthCore") or str(body.name).begins_with("SouthCore"):
				# Butt against the perpendicular trim instead of overlapping its top face.
				var cap_cut := size.z / 2 + 0.06
				cap_size.x -= cap_cut
				cap_at.x -= signf(body.position.x) * cap_cut / 2
				var plinth_cut := size.z / 2 + 0.025
				plinth_size.x -= plinth_cut
				plinth_at.x -= signf(body.position.x) * plinth_cut / 2
			if str(body.name).begins_with("WestCore") or str(body.name).begins_with("EastCore"):
				cap_size.z += size.x / 2
				cap_at.z += signf(body.position.z) * size.x / 4
				plinth_size.z += size.x / 2
				plinth_at.z += signf(body.position.z) * size.x / 4
			box(group, "WallCoping", cap_at, cap_size, CREAM)
			box(group, "WallPlinth", plinth_at, plinth_size, CLAY)
			if "SpawnScreen" in body.name:
				for side in [-1, 1]:
					for z in range(-7, 8):
						box(group, "CeramicBorder", Vector3(side * (size.x / 2 + 0.012), 0.8, z * 0.5), Vector3(0.025, 0.22, 0.44), TEAL if z % 2 == 0 else CREAM)
	layout.free()
	var weathering := preload("res://tools/bake_facade_weathering.gd").new(load("res://assets/environment/weathering/plaster_dusty.png"), load(KENNEY + "Textures/colormap.png"))
	for child in art.get_children():
		if str(child.name).begins_with("Facade"):
			bake_facade(child)
			weathering.apply(child)
			architecture_collision(child)
	var packed := PackedScene.new()
	packed.pack(art)
	var error := ResourceSaver.save(packed, "res://scenes/environment/courtyard_art.tscn")
	if error != OK:
		push_error("Could not save courtyard art: %s" % error_string(error))
		art.free()
		quit(1)
		return
	if not preload("res://tools/stabilize_scene_text.gd").normalize("res://scenes/environment/courtyard_art.tscn"):
		art.free()
		quit(1)
		return
	art.free()
	quit()
