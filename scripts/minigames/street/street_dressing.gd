extends Node3D
## Decorative storefront clusters only; never adds collision or gameplay obstacles.
const VIETNAM := "res://assets/psx-vietnam-street-free-sample/std/glb/"
static var scenes := {}
static var boxes := {}
static var prop_meshes := {}
var section_count := 2

func _ready() -> void:
	name = "StreetDressing"
	# Buildings stay behind the end limits; foreground corners leave the starts clear.
	var finish: float = preload("res://scripts/minigames/street/street_route.gd").finish_z(section_count)
	for arrival in [false, true]:
		var row := preload("res://scripts/minigames/street/street_shopfronts.gd").new()
		row.name = "MarketArrival" if arrival else "StartingShops"
		row.position = Vector3(0, 0.03, finish - 5.8 if arrival else 20.5)
		row.rotation.y = 0.0 if arrival else PI
		row.arrival = arrival
		add_child(row)
	cafe(Vector3(-3.2, 0.03, 14.8), 0)
	cafe(Vector3(6.0, 0.03, 15.1), PI * 0.3)
	# Seat both groups inside the gap between the shop rows, clear of the produce counter.
	cafe(Vector3(-2.65, 0.03, finish - 3.1), PI * 0.5)
	cafe(Vector3(2.65, 0.03, finish - 3.1), PI * 0.5)
	shade_tree(Vector3(-8.4, 0.03, 15.4))
	shade_tree(Vector3(-10.2, 0.03, finish - 1.45))
	if section_count > 1:
		coffee_stand(Vector3(-9.5, 0.03, -13.75))
		drain(Vector3(-6.6, 0.016, -11.64))
		cafe(Vector3(22.5, 0.03, -13.75), 0)
	var parked := place(self, "res://assets/vehicles/LowPolyJapaneseVehiclesFree/models/kuruma_scooter_01.glb", Vector3(-11, 0.03, 13.7))
	parked.rotation.y = PI * 0.5

func coffee_stand(at: Vector3) -> void:
	var stand := Node3D.new()
	stand.name = "SidewalkCoffee"
	stand.position = at
	add_child(stand)
	# The front serving edge projects beyond the canopy, facing the isometric camera.
	var wood := Color("99674f")
	var cream := Color("efe1b6")
	var teal := Color("39796e")
	var parts: Array = [
		[Vector3(-0.9, 0.46, 0.70), Vector3(1.65, 0.9, 0.7), wood],
		[Vector3(-0.9, 0.94, 0.70), Vector3(1.78, 0.09, 0.82), cream],
	]
	for x in [-1.95, 0.85]:
		for z in [-0.98, 0.54]:
			parts.append([Vector3(x, 1.06, z), Vector3(0.06, 2.12, 0.06), wood])
	for stripe in 7:
		var x := -1.96 + stripe * 0.47
		var color := teal if stripe % 2 == 0 else cream
		parts.append([Vector3(x, 2.15, -0.23), Vector3(0.47, 0.09, 1.95), color])
		parts.append([Vector3(x, 2.03, 0.715), Vector3(0.47, 0.22, 0.06), color])
	var cube := BoxMesh.new()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	cube.material = paint
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = cube
	batch.instance_count = parts.size()
	for i in parts.size():
		var part: Array = parts[i]
		batch.set_instance_transform(i, Transform3D(Basis.from_scale(part[1]), part[0]))
		batch.set_instance_color(i, part[2])
	var structure := MultiMeshInstance3D.new()
	structure.multimesh = batch
	stand.add_child(structure)
	prop(stand, "Thermos", column(0.145, 0.12, 0.46), Vector3(-0.30, 1.215, 0.93), teal)
	prop(stand, "ThermosLid", column(0.11, 0.10, 0.09), Vector3(-0.30, 1.49, 0.93), cream)
	var table_path := VIETNAM + "table_plastic.glb"
	place(stand, table_path, Vector3(1.35, 0, 0.05))
	var table_bounds: AABB = boxes[table_path]
	for offset: Vector2 in [Vector2(-0.17, 0.12), Vector2(0.17, -0.12)]:
		var base := Vector3(1.35 + offset.x, table_bounds.size.y, 0.05 + offset.y)
		prop(stand, "CoffeeCup", column(0.055, 0.075, 0.13), base + Vector3.UP * 0.065, cream)
		prop(stand, "Coffee", column(0.059, 0.059, 0.004), base + Vector3.UP * 0.132, Color("503526"))
	for seat in [Vector3(0.6, 0, 0.65), Vector3(1.55, 0, -0.72), Vector3(2.12, 0, 0.38)]:
		var stool := place(stand, VIETNAM + "stool_red.glb", seat)
		stool.rotation.y = atan2(1.35 - seat.x, 0.05 - seat.z)

func cafe(at: Vector3, yaw: float) -> void:
	var group := Node3D.new()
	group.position = at
	group.rotation.y = yaw
	add_child(group)
	place(group, VIETNAM + "table_plastic.glb", Vector3.ZERO)
	for position in [Vector3(-0.75, 0, 0), Vector3(0.75, 0, 0), Vector3(0, 0, 0.8)]:
		place(group, VIETNAM + "stool_red.glb", position)
	# A freestanding canopy beside the seating, with its own compact foot.
	var pole := Vector3(-0.9, 0, -0.65)
	prop(group, "ParasolFoot", column(0.30, 0.24, 0.15), pole + Vector3.UP * 0.075, Color("85877a"))
	prop(group, "ParasolPole", column(0.045, 0.045, 2.05), pole + Vector3.UP * 1.025, Color("826746"))
	prop(group, "ParasolCanopy", column(1.02, 0.09, 0.43), pole + Vector3.UP * 2.10, Color("548d79"))

func shade_tree(at: Vector3) -> void:
	var tree := Node3D.new()
	tree.position = at
	add_child(tree)
	prop(tree, "TreeBed", column(0.70, 0.74, 0.13), Vector3.UP * 0.065, Color("967d62"))
	prop(tree, "Trunk", column(0.23, 0.13, 2.9), Vector3.UP * 1.45, Color("806e59"))
	var crown := SphereMesh.new()
	crown.radial_segments = 9
	crown.rings = 3
	for lobe: Vector3 in [Vector3(-0.65, 2.8, 0.08), Vector3(0.62, 3.02, -0.25), Vector3(-0.13, 3.45, 0.32)]:
		var leaves := prop(tree, "Leaves", crown, lobe, Color("699365") if lobe.y > 3.3 else Color("568568"))
		leaves.scale = Vector3(2.25, 1.52, 2.04)

func drain(at: Vector3) -> void:
	var plate := prop(self, "DrainPlate", BoxMesh.new(), at, Color("424f50"))
	plate.scale = Vector3(1.12, 0.024, 0.41)
	for i in 8:
		var slat := prop(self, "DrainSlat", BoxMesh.new(), at + Vector3(-0.48 + i * 0.137, 0.017, 0), Color("808b87"))
		slat.scale = Vector3(0.045, 0.012, 0.36)

func column(bottom: float, top: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 0
	return mesh

func prop(parent: Node3D, kind: String, shape: PrimitiveMesh, at: Vector3, color: Color) -> MeshInstance3D:
	var key := kind + color.to_html()
	if not prop_meshes.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.9
		shape.material = material
		prop_meshes[key] = shape
	var instance := MeshInstance3D.new()
	instance.name = kind
	instance.mesh = prop_meshes[key]
	instance.position = at
	parent.add_child(instance)
	return instance

func place(parent: Node3D, path: String, at: Vector3, fit := Vector3.ZERO) -> Node3D:
	if not scenes.has(path):
		scenes[path] = load(path)
	var model: Node3D = scenes[path].instantiate()
	if not boxes.has(path):
		boxes[path] = measure(model, Transform3D.IDENTITY)
	var box: AABB = boxes[path]
	if fit != Vector3.ZERO:
		model.scale = Vector3.ONE * minf(fit.x / box.size.x, minf(fit.y / box.size.y, fit.z / box.size.z))
	model.position = at - Vector3(box.get_center().x, box.position.y, box.get_center().z) * model.scale
	parent.add_child(model)
	return model

static func measure(node: Node3D, parent: Transform3D) -> AABB:
	var transform := parent * node.transform
	var result := AABB()
	if node is MeshInstance3D and node.mesh != null:
		result = transform * node.mesh.get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var box := measure(child, transform)
			if box.size.length_squared() > 0:
				result = box if result.size.length_squared() == 0 else result.merge(box)
	return result
