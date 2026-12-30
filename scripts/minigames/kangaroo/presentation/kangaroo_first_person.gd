extends Node3D
## Camera-space arms and reticle for the two kangaroo courses.

var reticle: Control
var phase := 0.0
var bob := 0.0
var outback := false
var arms: Array[MeshInstance3D] = []
var landing := 0.0
var last_vertical := 0.0
static var folded_paw: ArrayMesh

static func paw_mesh() -> ArrayMesh:
	if folded_paw != null:
		return folded_paw
	var source := preload("res://assets/kangaroo/forepaw.obj")
	folded_paw = ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for index in vertices.size():
			var point := vertices[index]
			var curl := 1.0 - smoothstep(-.065, .012, point.z)
			point = Basis(Vector3.RIGHT, 2.25 * curl) * point
			point *= lerpf(1.0, .55, curl)
			point.x -= curl * .04
			vertices[index] = point
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = null
		arrays[Mesh.ARRAY_TANGENT] = null
		var temporary := ArrayMesh.new()
		temporary.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var builder := SurfaceTool.new()
		builder.create_from(temporary, 0)
		builder.generate_normals()
		builder.commit(folded_paw)
	return folded_paw

func build_legacy_paws() -> void:
	var mount := preload("res://assets/kangaroo/kangaroo.glb").instantiate()
	for source: MeshInstance3D in mount.find_children("*", "MeshInstance3D", true, false):
		if source.name.to_lower().begins_with("kangaroo"):
			for side in [-1, 1]:
				var paw := MeshInstance3D.new()
				paw.mesh = paw_mesh()
				paw.material_override = source.mesh.surface_get_material(0)
				paw.position = Vector3(side * .29, -.27, -.55)
				# The elbow continues below the frame, with the fingertips folding forward away from the rider.
				var elbow_axis := Vector3(side * .10, -1, -.12).normalized()
				var back_axis := Vector3(0, .12, -1)
				var width_axis := back_axis.cross(elbow_axis).normalized()
				paw.basis = Basis(width_axis * -side * 2.0, elbow_axis.cross(width_axis).normalized(), elbow_axis * 1.6)
				paw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(paw)
			break
	mount.free()

func _ready() -> void:
	if outback:
		scale = Vector3.ONE*.32
		var mesh := preload("res://scripts/minigames/kangaroo/presentation/outback_forearm.gd").new().build()
		for side in [1,-1]:
			var arm := MeshInstance3D.new()
			arm.mesh = mesh
			arm.scale.x = side
			arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(arm)
			arms.append(arm)
	else:
		build_legacy_paws()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	reticle = Control.new()
	reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(reticle)
	reticle.draw.connect(_draw_reticle)
	reticle.resized.connect(reticle.queue_redraw)

func _draw_reticle() -> void:
	var center := reticle.size * .5
	reticle.draw_circle(center, 3.0, Color("192c46"))
	reticle.draw_circle(center, 1.6, Color("fff5e6"))

func present(delta: float, enabled: bool, velocity: Vector3) -> void:
	reticle.visible = enabled
	visible = enabled
	if enabled:
		var speed := Vector2(velocity.x, velocity.z).length()
		phase = fmod(phase + delta * speed, TAU)
		if outback:
			if last_vertical < -2.0 and velocity.y >= 0:
				landing = minf(.035,-last_vertical*.003)
			last_vertical = velocity.y
			landing *= exp(-12*delta)
			var lift := clampf(velocity.y*.002,-.019,.021)
			bob = lerpf(bob,lift-landing,1-exp(-18*delta))
			for i in arms.size():
				var swing := sin(phase+i*PI)*minf(speed*.001,.009)
				arms[i].position = Vector3(sin(phase)*.004,bob+swing-.015,-lift-swing)
			return
		bob = lerpf(bob, sin(phase)*minf(.012,speed*.0015) + clampf(velocity.y*.002,-.016,.016), 1-exp(-12*delta))
		position.y = bob
