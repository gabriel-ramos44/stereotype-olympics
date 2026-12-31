extends RefCounted
## Machete model shared by the fighters and the first-person view.
const ROOT := Vector3(0, 0.115, 0)
const TIP := Vector3(-0.055, 0.68, 0)
const THICKNESS := 0.0115
const BEVEL := 0.036
const SPINE := [Vector2(-0.026, 0.115), Vector2(-0.027, 0.20), Vector2(-0.031, 0.30), Vector2(-0.036, 0.40), Vector2(-0.041, 0.48), Vector2(-0.046, 0.55), Vector2(-0.050, 0.60), Vector2(-0.053, 0.645), Vector2(TIP.x, TIP.y)]
const EDGE := [Vector2(0.034, 0.115), Vector2(0.050, 0.20), Vector2(0.069, 0.30), Vector2(0.088, 0.41), Vector2(0.095, 0.495), Vector2(0.083, 0.565), Vector2(0.046, 0.615), Vector2(-0.004, 0.652), Vector2(TIP.x, TIP.y)]
# Height, center, half width, half depth, shade.
const HANDLE := [[-0.143, 0.010, 0.0, 0.0, 0.8], [-0.142, 0.010, 0.022, 0.017, 0.85], [-0.134, 0.010, 0.034, 0.026, 1.0], [-0.118, 0.008, 0.036, 0.028, 1.0], [-0.100, 0.003, 0.030, 0.026, 0.9], [-0.080, 0.0, 0.0245, 0.0235, 0.85], [0.0, 0.0, 0.0255, 0.024, 1.0], [0.080, 0.0, 0.0235, 0.023, 0.85], [0.104, 0.0, 0.025, 0.024, 0.6]]
const BOLSTER := [[0.098, 0.003, 0.0, 0.0, 0.7], [0.098, 0.003, 0.032, 0.026, 0.7], [0.102, 0.003, 0.037, 0.030, 1.0], [0.120, 0.004, 0.038, 0.029, 1.0], [0.127, 0.004, 0.034, 0.022, 1.1], [0.129, 0.004, 0.0, 0.0, 0.8]]
const PIN := [[-0.032, 0.0, 0.0, 0.0, 1.1], [-0.031, 0.0, 0.007, 0.007, 1.1], [-0.027, 0.0, 0.010, 0.010, 0.8], [0.027, 0.0, 0.010, 0.010, 0.8], [0.031, 0.0, 0.007, 0.007, 1.1], [0.032, 0.0, 0.0, 0.0, 1.1]]
static var shared: ArrayMesh

static func create(own_shadows := true) -> MeshInstance3D:
	if shared == null:
		shared = build()
	var model := MeshInstance3D.new()
	model.mesh = shared
	if not own_shadows:
		model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in shared.get_surface_count():
			var paint := shared.surface_get_material(surface).duplicate() as StandardMaterial3D
			paint.disable_receive_shadows = true
			model.set_surface_override_material(surface, paint)
	return model

static func build() -> ArrayMesh:
	var steel := SurfaceTool.new()
	steel.begin(Mesh.PRIMITIVE_TRIANGLES)
	blade(steel)
	turned(steel, BOLSTER, Color("6f787b"))
	var mesh := finish(steel, null, 0.4, 0.42)
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	turned(wood, HANDLE, Color("6e4329"))
	finish(wood, mesh, 0.0, 0.72)
	var brass := SurfaceTool.new()
	brass.begin(Mesh.PRIMITIVE_TRIANGLES)
	turned(brass, PIN, Color("d9a441"), Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0.010, -0.121, 0)))
	return finish(brass, mesh, 0.4, 0.4)

static func finish(tool: SurfaceTool, mesh: ArrayMesh, metallic: float, roughness: float) -> ArrayMesh:
	tool.generate_normals()
	mesh = tool.commit(mesh)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.metallic = metallic
	paint.roughness = roughness
	mesh.surface_set_material(mesh.get_surface_count() - 1, paint)
	return mesh

static func curve(points: Array, step: int) -> Vector2:
	var index := mini(step / 4, points.size() - 2)
	return points[index].cubic_interpolate(points[index + 1], points[maxi(0, index - 1)], points[mini(points.size() - 1, index + 2)], step / 4.0 - index)

static func blade(tool: SurfaceTool) -> void:
	var rings := []
	for step in (SPINE.size() - 1) * 4 + 1:
		var back := curve(SPINE, step)
		var across := curve(EDGE, step) - back
		var width := maxf(across.length(), 0.0001)
		# Unsharpened by the handle; the ground edge then keeps an even width.
		var ground := minf(BEVEL * smoothstep(0.125, 0.21, back.y) + 0.004, width * 0.5) / width
		var half := THICKNESS * minf(1.0, width / 0.07)
		var chamfer := minf(0.006 / width, 0.2)
		var ring := PackedVector3Array()
		for corner in [[1.0, 0.0], [1.0 - ground, half], [chamfer, half], [0.0, half * 0.5], [0.0, -half * 0.5], [chamfer, -half], [1.0 - ground, -half]]:
			var at: Vector2 = back + across * corner[0]
			ring.append(Vector3(at.x, at.y, corner[1]))
		rings.append(ring)
	var keen := Color("f4f8f8")
	var bevel := Color("cfdadc")
	var flat := Color("94a1a7")
	var dark := Color("7d8a91")
	var bands := [[keen, bevel], [flat, dark], [bevel, bevel], [dark, dark], [bevel, bevel], [dark, flat], [bevel, keen]]
	for row in rings.size() - 1:
		for column in bands.size():
			quad(tool, rings, row, column, bands[column], 1.0, 1.0, column + 1)

static func turned(tool: SurfaceTool, profile: Array, color: Color, place := Transform3D.IDENTITY) -> void:
	var rings := []
	for row in profile:
		var ring := PackedVector3Array()
		for corner in 16:
			# Squared circle: flat enough to grip, without sharp corners.
			var side := Vector2.from_angle(corner * TAU / 16)
			side /= pow(pow(absf(side.x), 3.0) + pow(absf(side.y), 3.0), 1.0 / 3.0)
			ring.append(place * Vector3(row[1] + side.x * row[2], row[0], side.y * row[3]))
		rings.append(ring)
	for row in rings.size() - 1:
		for column in 16:
			quad(tool, rings, row, column, [color, color], profile[row][4], profile[row + 1][4], 0)

static func quad(tool: SurfaceTool, rings: Array, row: int, column: int, band: Array, low: float, high: float, group: int) -> void:
	var next: int = (column + 1) % rings[row].size()
	tool.set_smooth_group(group)
	for corner in [[0, 0], [0, 1], [1, 0], [0, 1], [1, 1], [1, 0]]:
		var tint: Color = band[corner[1]] * (high if corner[0] else low)
		tool.set_color(Color(tint, 1.0))
		tool.add_vertex(rings[row + corner[0]][next if corner[1] else column])
