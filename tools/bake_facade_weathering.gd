# Keep the original palette UVs and bake the ground-level stains into vertex colors.
extends RefCounted
var dusty: Image
var palette: Image
var facade := ShaderMaterial.new()
func _init(dust_texture: Texture2D, palette_texture: Texture2D) -> void:
	facade.shader = preload("res://assets/environment/india_facade.gdshader")
	facade.set_shader_parameter("palette",palette_texture)
	facade.set_shader_parameter("plaster",dust_texture)
	facade.set_shader_parameter("wear",preload("res://assets/environment/india_wear.res"))
	dusty = dust_texture.get_image()
	palette = palette_texture.get_image()
	if dusty.is_compressed(): dusty.decompress()
	if palette.is_compressed(): palette.decompress()
func apply(house: Node3D) -> void:
	for node in house.get_children():
		if not node is MeshInstance3D: continue
		var material: StandardMaterial3D = node.material_override
		if not material or not material.albedo_texture or not "colormap" in material.albedo_texture.resource_path: continue
		var result := ArrayMesh.new()
		for surface_index in node.mesh.get_surface_count():
			var arrays: Array = node.mesh.surface_get_arrays(surface_index)
			var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var colors := PackedColorArray()
			for i in positions.size():
				var original := palette.get_pixel(clampi(int(uv[i].x * palette.get_width()), 0, palette.get_width()-1), clampi(int(uv[i].y * palette.get_height()), 0, palette.get_height()-1))
				var tint := Color.WHITE
				# Only pale plaster, never blue glazing, timber, canvas or accessories.
				if original.r > 0.65 and original.g > 0.55 and original.b > 0.35 and original.b < original.g and original.r < original.g * 1.4 and absf(normals[i].y) < 0.5 and positions[i].y < 2.6:
					var horizontal: float = positions[i].x if absf(normals[i].z) > 0.5 else positions[i].z
					var x := int(fposmod(horizontal / 5.0 + house.position.x * 0.031 + house.position.z * 0.017, 1.0) * (dusty.get_width()-1))
					var y := int((1.0 - clampf(positions[i].y / 2.6, 0.0, 1.0)) * (dusty.get_height()-1))
					var stain := dusty.get_pixel(x, y)
					var clean := dusty.get_pixel(x, 0)
					tint = Color(clampf(stain.r / clean.r, 0.65, 1.0), clampf(stain.g / clean.g, 0.65, 1.0), clampf(stain.b / clean.b, 0.65, 1.0))
				colors.append(tint)
			arrays[Mesh.ARRAY_COLOR] = colors
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		node.mesh = result
		node.material_override = facade
