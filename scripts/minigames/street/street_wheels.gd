extends RefCounted
## Per-instance wheel transforms; imported meshes/materials stay shared.
class Wheel:
	var node: MeshInstance3D
	var rest: Basis
	var radius: float
	var front: bool
	var center: Vector3
	var angle := 0.0

var wheels: Array[Wheel] = []
var steering := 0.0
var wheelbase := 2.0

func setup(model: Node3D) -> void:
	var scaled := Transform3D(Basis.from_scale(model.scale), Vector3.ZERO)
	for child in model.get_children():
		if child is Node3D:
			collect(child, scaled)
	var front := -INF
	var rear := INF
	for wheel in wheels:
		front = maxf(front, wheel.center.z)
		rear = minf(rear, wheel.center.z)
	if not wheels.is_empty():
		wheelbase = maxf(0.5, front - rear)

func collect(node: Node3D, parent: Transform3D) -> void:
	var transform := parent * node.transform
	var label := String(node.name).to_lower()
	if node is MeshInstance3D and "wheel" in label and node.mesh != null:
		var box: AABB = transform * node.mesh.get_aabb()
		var wheel := Wheel.new()
		wheel.node = node
		wheel.rest = node.basis
		wheel.radius = maxf(0.05, box.size.y * 0.5)
		wheel.front = label.begins_with("wheel_f") or label.ends_with("wheel_front")
		wheel.center = transform.origin
		wheels.append(wheel)
	for child in node.get_children():
		if child is Node3D:
			collect(child, transform)

func advance(distance: float, yaw_change: float, delta: float) -> void:
	# Bicycle-model steering from actual body curvature, including countersteer on exit.
	var target := 0.0
	if distance > 0.0001:
		target = clampf(atan(wheelbase * yaw_change / distance), -0.45, 0.45)
	steering = lerpf(steering, target, 1.0 - exp(-16.0 * delta))
	var turn := Basis(Vector3.UP, steering)
	for wheel in wheels:
		wheel.angle = fposmod(wheel.angle + distance / wheel.radius, TAU)
		var spin := Basis(Vector3.RIGHT, wheel.angle)
		wheel.node.basis = (turn * spin if wheel.front else spin) * wheel.rest

func reset() -> void:
	steering = 0.0
	for wheel in wheels:
		wheel.angle = 0.0
		wheel.node.basis = wheel.rest
