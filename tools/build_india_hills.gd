# Offline, level-specific landscape silhouettes. Two opaque meshes; no runtime script.
extends RefCounted
const SEGMENTS := 96
const ROWS := 5
func build() -> Node3D:
	var hills := Node3D.new()
	hills.name = "IndiaDistantHills"
	for layer in range(2):
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in range(ROWS):
			for step in range(SEGMENTS):
				var a := point(layer, row, step)
				var b := point(layer, row+1, step)
				var c := point(layer, row, step+1)
				var d := point(layer, row+1, step+1)
				triangle(surface, a, b, c, layer)
				triangle(surface, c, b, d, layer)
		surface.index()
		var mesh := MeshInstance3D.new()
		mesh.name = "NearRidges" if layer == 0 else "FarRidges"
		mesh.mesh = surface.commit()
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		# The depth fog is already opaque at 68 m. Bake atmospheric colors here instead,
		# preserving two distinct distant layers without weakening fog in the arena.
		material.disable_fog = true
		mesh.material_override = material
		hills.add_child(mesh)
	return hills
func point(layer: int, row: int, step: int) -> Vector3:
	var angle := TAU * float(step % SEGMENTS) / SEGMENTS
	var t := float(row) / ROWS
	var radius := (105.0 if layer == 0 else 205.0) + t * (85.0 if layer == 0 else 130.0)
	var profile := 0.0
	for index in range(3):
		var center: float = [0.35, 2.7, 4.7][index] + layer * 0.6
		var delta := absf(wrapf(angle-center, -PI, PI))
		var width: float = [0.48, 0.65, 0.46][index]
		var peak := exp(-pow(delta / width, 2) * 1.6)
		profile = maxf(profile, maxf(peak - 0.08, 0.0))
	var shoulders := 0.91 + sin(angle * 7 + layer) * 0.06 + cos(angle * 13) * 0.03
	var height := profile * shoulders * sin(t * PI) * (61.0 if layer == 0 else 90.0)
	return Vector3(cos(angle) * radius * 1.08, height - 0.4, sin(angle) * radius)
func triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, layer: int) -> void:
	var normal := (b-a).cross(c-a).normalized()
	if normal.y < 0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	var tint := Color(0.57, 0.51, 0.42) if layer == 0 else Color(0.65, 0.62, 0.54)
	var light := 0.96 + normal.dot(Vector3(-0.5,0.7,-0.5).normalized()) * 0.04
	surface.set_color(Color(tint.r * light, tint.g * light, tint.b * light))
	surface.set_normal(normal)
	for vertex in [a,b,c]: surface.add_vertex(vertex)
