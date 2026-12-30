extends Node3D
## Decorative storefront clusters only; never adds collision or gameplay obstacles.
const Vendor = preload("res://scripts/minigames/street/street_vendor_details.gd")
const VIETNAM := "res://assets/psx-vietnam-street-free-sample/std/glb/"
static var scenes := {}
static var boxes := {}
static var prop_meshes := {}
var section_count := 2
var physics: Node3D

func _ready() -> void:
	name = "StreetDressing"
	physics = preload("res://scripts/minigames/street/street_prop_physics.gd").new()
	add_child(physics)
	# Buildings stay behind the end limits; foreground corners leave the starts clear.
	var finish: float = preload("res://scripts/minigames/street/street_route.gd").finish_z(section_count)
	for arrival in [false, true]:
		var row := preload("res://scripts/minigames/street/street_shopfronts.gd").new()
		row.name = "MarketArrival" if arrival else "StartingShops"
		row.position = Vector3(0, 0.03, finish - 5.8 if arrival else 20.5)
		row.rotation.y = 0.0 if arrival else PI
		row.arrival = arrival
		add_child(row)
	var vendor := Vendor.new()
	vendor.flower_bike(Vector3(-6.48,0.03,13.47))
	vendor.flush(self)
	cafe(Vector3(-3.2, 0.03, 14.1), 0, true)
	cafe(Vector3(6.0, 0.03, 15.1), PI * 0.3)
	# Seat both groups inside the gap between the shop rows, clear of the produce counter.
	cafe(Vector3(-2.65, 0.03, finish - 2.45), PI * 0.5)
	cafe(Vector3(2.65, 0.03, finish - 2.45), PI * 0.5)
	shade_tree(Vector3(-8.6, 0.03, 13.65), 5.2)
	shade_tree(Vector3(-10.2, 0.03, finish - 1.45), 4.5)
	if section_count > 1:
		coffee_stand(Vector3(-9.5, 0.03, -13.75))
		citrus_pot(Vector3(7.6,0.03,-13.75))
		var wares := Vendor.new()
		wares.woven_bins(Vector3(8.52,0.03,-13.9))
		wares.flush(self)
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
	var cart := Vendor.new()
	cart.bread_cart()
	cart.basket(Vector3(0.34,0.03,-0.24),Vendor.GOLD)
	cart.flush(stand)
	var counter := prop(stand, "CounterCollision", BoxMesh.new(), Vector3(-0.9, 0.46, 0.70), wood)
	counter.scale = Vector3(1.65, 0.9, 0.7)
	physics.install(counter, false)
	counter.hide()
	var thermos := prop(stand, "Thermos", column(0.145, 0.12, 0.46), Vector3(-0.30, 1.215, 0.93), teal)
	prop(stand, "ThermosLid", column(0.11, 0.10, 0.09), Vector3(-0.30, 1.49, 0.93), cream).reparent(thermos.get_parent(), true)
	var table_path := VIETNAM + "table_plastic.glb"
	var table := place(stand, table_path, Vector3(1.35, 0, 0.05))
	serve_coffee(table,boxes[table_path].size.y)
	for seat in [Vector3(0.6, 0, 0.65), Vector3(1.55, 0, -0.72), Vector3(2.12, 0, 0.38)]:
		var stool := place(stand, VIETNAM + "stool_red.glb", seat)
		stool.rotation.y = atan2(1.35 - seat.x, 0.05 - seat.z)

func serve_coffee(table: Node3D, height: float) -> void:
	var drinks := Vendor.new()
	for side in [-1,1]:
		drinks.coffee(Vector3(side*0.18,height*0.5,side*0.10))
	drinks.flush(table.get_parent())

func cafe(at: Vector3, yaw: float, served := false) -> void:
	var group := Node3D.new()
	group.position = at
	group.rotation.y = yaw
	add_child(group)
	var table := place(group, VIETNAM + "table_plastic.glb", Vector3.ZERO)
	if served:
		serve_coffee(table,boxes[VIETNAM + "table_plastic.glb"].size.y)
	for position in [Vector3(-0.75, 0, 0), Vector3(0.75, 0, 0), Vector3(0, 0, 0.8)]:
		place(group, VIETNAM + "stool_red.glb", position)
	# A freestanding canopy beside the seating, with its own compact foot.
	var pole := Vector3(-0.9, 0, -0.65)
	if served:
		var trim := Vendor.new()
		trim.parasol_trim(pole+Vector3.UP*2.10)
		trim.flush(group)
	prop(group, "ParasolFoot", column(0.30, 0.24, 0.15), pole + Vector3.UP * 0.075, Color("85877a"))
	prop(group, "ParasolPole", column(0.045, 0.045, 2.05), pole + Vector3.UP * 1.025, Color("826746"))
	prop(group, "ParasolCanopy", column(1.02, 0.09, 0.43), pole + Vector3.UP * 2.10, Color("548d79"))

func citrus_pot(at: Vector3) -> void:
	var pot := Node3D.new()
	pot.position = at
	add_child(pot)
	prop(pot,"ClayPot",column(0.30,0.46,0.57),Vector3.UP*0.285,Color("b95732"))
	prop(pot,"PotRim",column(0.49,0.49,0.10),Vector3.UP*0.55,Color("df7744"))
	var plant := MeshInstance3D.new()
	plant.mesh = preload("res://scripts/minigames/street/street_foliage.gd").mesh("citrus")
	pot.add_child(plant)

func shade_tree(at: Vector3, height: float) -> void:
	var tree := Node3D.new()
	tree.position = at
	add_child(tree)
	prop(tree, "TreeBed", column(0.70, 0.74, 0.13), Vector3.UP * 0.065, Color("967d62"))
	var model := MeshInstance3D.new()
	model.mesh = preload("res://scripts/minigames/street/street_foliage.gd").mesh("tree")
	model.scale = Vector3.ONE * height / 4.8
	tree.add_child(model)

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
	if kind in ["Trunk", "ParasolPole", "Thermos"]:
		physics.install(instance, kind == "Thermos", 0.6)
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
	physics.install(model, "stool" in path or "table" in path, 1.5 if "stool" in path else 4.0)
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
