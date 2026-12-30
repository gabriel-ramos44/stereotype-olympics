extends Node3D
## Camera-space presentation with an original single-arm mesh assembly.
const Shapes = preload("res://scripts/prototypes/knife_step/knife.gd")
var grip := Node3D.new()
var hand := Node3D.new()
var forearm := Node3D.new()
const WRIST := Vector3(0.005, -0.054, 0.047)
const ARM_AXIS := Vector3(0.23, -0.48, 0.29) - WRIST
var cadence := 0.0
var contact_offset := Vector3.ZERO

func _ready() -> void:
	# Compress depth about the camera, preserving the projected hand size at close range.
	scale = Vector3.ONE * 0.105
	add_child(grip)
	grip.add_child(hand)
	# Right hand: knuckles outside, thumb toward the body.
	hand.rotation.y = 0.16
	hand.scale.x = -1
	add_child(forearm)
	var skin := Shapes.material(Color("bd8b69"))
	var sleeve := Shapes.material(Color("192c46"))
	var cuff := Shapes.material(Color("16877f"))
	var steel := Shapes.material(Color("aababc"))
	steel.metallic = 0.35
	var blade := MeshInstance3D.new()
	blade.mesh = Shapes.blade_mesh()
	blade.material_override = steel
	grip.add_child(blade)
	Shapes.box(grip, Vector3(0.046, 0.22, 0.045), Vector3.ZERO, Shapes.material(Color("603d2c")))
	Shapes.box(grip, Vector3(0.06, 0.025, 0.052), Vector3(0, 0.112, 0), steel)
	# Flattened palm with a separate thumb pad, rather than a round capsule.
	tube(PackedVector3Array([Vector3(0.008, -0.068, 0.047), Vector3(0, -0.040, 0.044), Vector3(-0.002, 0.004, 0.044), Vector3(-0.006, 0.037, 0.042), Vector3(-0.008, 0.055, 0.037)]), PackedFloat32Array([0.027, 0.043, 0.049, 0.044, 0.027]), skin, Vector2(0.46, 1))
	ellipsoid(Vector3(0.036, -0.024, 0.034), Vector3(0.024, 0.038, 0.021), skin)
	for finger in 4:
		var height := 0.043 - finger * 0.029
		var size := 1.0 - maxf(0, finger - 1) * 0.10
		tube(PackedVector3Array([
			Vector3(-0.029, height, 0.043), Vector3(-0.040, height, 0.020),
			Vector3(-0.036, height, -0.015), Vector3(-0.018, height, -0.033),
			Vector3(0.018, height, -0.031), Vector3(0.031, height, -0.015),
			Vector3(0.030, height, 0.012)
		]), PackedFloat32Array([0.014 * size, 0.015 * size, 0.014 * size, 0.013 * size, 0.012 * size, 0.011 * size, 0.009 * size]), skin)
	tube(PackedVector3Array([Vector3(0.035, -0.035, 0.042), Vector3(0.057, -0.005, 0.025), Vector3(0.055, 0.028, -0.004), Vector3(0.035, 0.045, -0.037), Vector3(0.004, 0.041, -0.049)]), PackedFloat32Array([0.020, 0.018, 0.016, 0.014, 0.010]), skin)
	tube(PackedVector3Array([WRIST, Vector3(0.035, -0.115, 0.072), Vector3(0.071, -0.19, 0.11)]), PackedFloat32Array([0.031, 0.034, 0.041]), skin, Vector2.ONE, forearm)
	tube(PackedVector3Array([Vector3(0.061, -0.17, 0.10), Vector3(0.081, -0.215, 0.122)]), PackedFloat32Array([0.044, 0.046]), cuff, Vector2.ONE, forearm)
	tube(PackedVector3Array([Vector3(0.077, -0.205, 0.12), Vector3(0.13, -0.32, 0.18), Vector3(0.23, -0.48, 0.29), Vector3(0.35, -0.71, 0.42)]), PackedFloat32Array([0.046, 0.052, 0.063, 0.071]), sleeve, Vector2.ONE, forearm)
	for mesh in find_children("*", "GeometryInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.material_override.disable_receive_shadows = true
	grip.scale = Vector3.ONE * 0.74

func ellipsoid(at: Vector3, size: Vector3, surface: Material) -> void:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1
	sphere.height = 2
	mesh.mesh = sphere
	mesh.scale = size
	mesh.position = at
	mesh.material_override = surface
	hand.add_child(mesh)

func tube(points: PackedVector3Array, radii: PackedFloat32Array, surface: Material, aspect := Vector2.ONE, parent: Node3D = hand) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var rings := (points.size() - 1) * 5 + 1
	for ring in rings:
		var index := mini(ring / 5, points.size() - 2)
		var weight := (ring - index * 5) / 5.0
		var a := points[index]
		var b := points[index + 1]
		var before := points[maxi(0, index - 1)]
		var after := points[mini(points.size() - 1, index + 2)]
		var center := a.cubic_interpolate(b, before, after, weight)
		var tangent := (b - a).normalized()
		var reference := Vector3.RIGHT if absf(tangent.dot(Vector3.UP)) > 0.95 else Vector3.UP
		var side := tangent.cross(reference).normalized()
		var up := side.cross(tangent).normalized()
		for corner in 12:
			var angle := corner * TAU / 12
			var normal := (side * cos(angle) / aspect.x + up * sin(angle) / aspect.y).normalized()
			var radial := side * cos(angle) * aspect.x + up * sin(angle) * aspect.y
			vertices.append(center + radial * lerpf(radii[index], radii[index + 1], weight))
			normals.append(normal)
			if ring < rings - 1:
				var v := ring * 12 + corner
				var next := ring * 12 + (corner + 1) % 12
				indices.append_array(PackedInt32Array([v, next, v + 12, next, next + 12, v + 12]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := MeshInstance3D.new()
	var geometry := ArrayMesh.new()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.mesh = geometry
	mesh.material_override = surface
	parent.add_child(mesh)

func update_pose(delta: float, weight: float, attack: Vector3, wrist: Basis, stepping: float, moving: float, settle: float) -> void:
	cadence += delta * moving * 9
	var target := attack * Vector3(0.72, 0.95, 0.85) + Vector3(0, -0.035, -0.23)
	var rest := Vector3(0.32, -0.365 + sin(cadence) * 0.008 * moving - stepping * 0.07, -0.61)
	grip.position = rest.lerp(target, weight) + contact_offset * settle
	grip.basis = wrist * 0.74
	position = Vector3.ZERO
	rotation.z = 0
	align_arm()

func align_tip(point: Vector3, amount := 1.0) -> void:
	# Keep the hand in frame and put the tip on the camera ray through the hit.
	var camera := get_parent() as Camera3D
	var eye := camera.get_camera_transform()
	var ray := eye.affine_inverse() * point
	if amount >= 1.0:
		contact_offset = Vector3.ZERO
	if ray.z >= -camera.near or not get_viewport().get_visible_rect().has_point(camera.unproject_position(point)):
		return
	var tip := grip.transform * Shapes.BLADE_TIP
	var projected := ray * (tip.z / ray.z)
	var correction := projected - tip
	if amount >= 1.0:
		contact_offset = correction
	grip.position += correction * amount
	position = camera.to_local(eye.origin)
	align_arm()

func align_arm() -> void:
	var joint := grip.transform * hand.transform * WRIST
	var toward_elbow := (Vector3(0.49, -0.66, -0.08) - joint).normalized()
	forearm.basis = Basis(Quaternion(ARM_AXIS.normalized(), toward_elbow)) * 0.74
	forearm.position = joint - forearm.basis * WRIST
