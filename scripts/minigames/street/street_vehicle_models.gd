extends RefCounted
## Presentation resources are loaded once; each vehicle owns only its node transforms.
const ROOT := "res://assets/vehicles/LowPolyJapaneseVehiclesFree/models/"
const CARS := ["kuruma_compact_01", "kuruma_kei_box_01", "kuruma_kei_truck_01"]
const COLORS := ["", "_b", "_c"]
static var scenes := {}
static var bounds := {}
static var shapes := {}

static func install(vehicle: AnimatableBody3D, variant: int, appearance: Resource) -> void:
	var model: String = "kuruma_scooter_01" if vehicle.motorcycle else CARS[variant % CARS.size()]
	model += COLORS[(variant / 3) % COLORS.size()]
	if not scenes.has(model):
		scenes[model] = load(ROOT + model + ".glb")
	var visual: Node3D = scenes[model].instantiate()
	visual.name = "VehicleModel"
	hide_shadows(visual)
	if vehicle.motorcycle:
		for stand in visual.find_children("*_stand", "MeshInstance3D", true, false):
			stand.hide()
	preload("res://scripts/minigames/street/street_vehicle_batch.gd").apply(visual, model)
	if not bounds.has(model):
		bounds[model] = measure(visual, Transform3D.IDENTITY)
	var box: AABB = bounds[model]
	# Pack front is +Z. Fit uniformly to the existing road footprint, without stretching.
	var factor: float = minf(vehicle.dimensions.x / box.size.z, vehicle.dimensions.z / box.size.x)
	visual.scale = Vector3.ONE * factor
	visual.rotation.y = PI * 0.5 * vehicle.direction
	var center := box.get_center()
	visual.position = -(visual.basis * Vector3(center.x, box.position.y, center.z))
	vehicle.dimensions.y = box.size.y * factor
	vehicle.dimensions.x = box.size.z * factor
	vehicle.dimensions.z = box.size.x * factor
	vehicle.position.y = 0.05 + vehicle.dimensions.y * 0.5
	visual.position.y -= vehicle.dimensions.y * 0.5
	vehicle.add_child(visual)
	var key: Vector3 = vehicle.dimensions
	if not shapes.has(key):
		var shape := BoxShape3D.new()
		shape.size = key
		shapes[key] = shape
	var collider := CollisionShape3D.new()
	collider.shape = shapes[key]
	vehicle.add_child(collider)
	if vehicle.motorcycle:
		var rider := preload("res://scripts/minigames/street/street_scooter_rider.gd").new()
		rider.name = "Rider"
		rider.appearance = appearance
		visual.add_child(rider)

static func hide_shadows(node: Node) -> void:
	if node is MeshInstance3D and "shadow" in node.name.to_lower():
		node.hide()
	for child in node.get_children():
		hide_shadows(child)

static func measure(node: Node3D, parent: Transform3D) -> AABB:
	var transform := parent * node.transform
	var result := AABB()
	if node is MeshInstance3D and node.visible and node.mesh != null:
		result = transform * node.mesh.get_aabb()
	for child in node.get_children():
		if child is Node3D and child.name != "Rider":
			var child_box := measure(child, transform)
			if child_box.size.length_squared() > 0:
				result = child_box if result.size.length_squared() == 0 else result.merge(child_box)
	return result
