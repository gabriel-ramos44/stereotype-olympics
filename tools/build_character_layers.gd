extends SceneTree
## Offline deterministic extraction for these two source skins; no generated imagery.
## Run after editing the sources; never runs during gameplay.
const SOURCES := [
	["indian_male", "res://assets/kenney_animated-characters-protagonists/Skins/indian-male-1.png", "res://assets/characters/faces/indian-clean-face.png"],
	["japanese_male", "res://assets/characters/faces/japanese_male/skin-clean.png", "res://assets/characters/faces/japanese_male/skin-clean.png"],
]
const OUTPUT := "res://assets/characters/layers/"

func _initialize() -> void:
	for source in SOURCES:
		extract(source[0], source[1], source[2])
	make_guides()
	print("Character layers and UV guides rebuilt without AI generation.")
	quit()

func extract(id: String, original_path: String, clean_path: String) -> void:
	var original := Image.load_from_file(original_path)
	var clean := Image.load_from_file(clean_path)
	assert(original != null and clean != null)
	var width := original.get_width()
	var height := original.get_height()
	assert(width == height)
	if clean.get_size() != original.get_size():
		clean.resize(width, height, Image.INTERPOLATE_BILINEAR)
	var skin_tone := original.get_pixel(int(width * 0.90), int(height * 0.65))
	var body := Image.create(width, height, false, Image.FORMAT_RGBA8)
	body.fill(skin_tone)
	var clothing := Image.create(width, height, false, Image.FORMAT_RGBA8)
	clothing.fill(Color.TRANSPARENT)
	for y in range(height):
		for x in range(width):
			var uv := Vector2((x + 0.5) / width, (y + 0.5) / height)
			var color := original.get_pixel(x, y)
			var head := uv.x < 0.625 and uv.y < 0.477
			var hand_region := (uv.x >= 0.805 and uv.y >= 0.13 and uv.y < 0.745) or (uv.x >= 0.60 and uv.y >= 0.512 and uv.y < 0.745)
			var hands := hand_region and color.r > 0.30 and color.r > color.g * 1.15 and color.g > color.b * 1.03
			# The Indian collar exposes skin. This source-specific cut is deliberately
			# bounded; it is not an automatic clothing detector for arbitrary skins.
			var chest := id == "indian_male" and Rect2(0.26, 0.69, 0.11, 0.14).has_point(uv) and color.r > color.g * 1.28 and color.g > color.b * 1.10 and color.r > 0.32
			if head:
				var face := Rect2(0.2490234375, 0.177734375, 0.12890625, 0.1015625)
				if face.has_point(uv):
					var edge := minf(minf(uv.x - face.position.x, face.end.x - uv.x), minf(uv.y - face.position.y, face.end.y - uv.y))
					color = color.lerp(clean.get_pixel(x, y), smoothstep(0.0, 0.004, edge))
				body.set_pixel(x, y, color)
			elif hands or chest:
				body.set_pixel(x, y, color)
			else:
				clothing.set_pixel(x, y, color)
	var directory := OUTPUT + id
	DirAccess.make_dir_recursive_absolute(directory)
	assert(body.save_png(directory + "/body.png") == OK)
	assert(clothing.save_png(directory + "/clothing.png") == OK)

func write_file(path: String, value: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert(file != null)
	file.store_string(value)

func make_guides() -> void:
	var model := load("res://assets/reanimated-char/character-medium.glb").instantiate() as Node3D
	var edges := {}
	var wire := ""
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node.mesh as Mesh
		if mesh == null:
			continue
		for surface in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(surface)
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for triangle in range(0, indices.size(), 3):
				for side in range(3):
					var a := uvs[indices[triangle + side]] * 1024
					var b := uvs[indices[triangle + (side + 1) % 3]] * 1024
					var key := str(a) + str(b) if str(a) < str(b) else str(b) + str(a)
					if not edges.has(key):
						edges[key] = true
						wire += '<path d="M%.2f %.2fL%.2f %.2f"/>' % [a.x, a.y, b.x, b.y]
	model.free()
	var start := '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">'
	var linework := '<g fill="none" stroke="#256b97" stroke-width="0.7">' + wire + '</g>'
	var directory := "res://assets/characters/templates"
	DirAccess.make_dir_recursive_absolute(directory)
	write_file(directory + "/uv-wireframe.svg", start + linework + '</svg>')
	var regions := '<rect width="1024" height="1024" fill="#f4f7fa"/>'
	regions += '<path d="M0 0H640V488H0Z" fill="#eab0a2"/><path d="M640 0H824V524H640Z" fill="#a8b6d0"/><path d="M824 133H1024V763H614V524H824Z" fill="#e9c995"/><path d="M0 488H614V1024H0Z" fill="#9ecac4"/><path d="M614 763H1024V1024H614Z" fill="#c2b4df"/>'
	var labels := '<g fill="#112c40" font-family="sans-serif" font-size="19" font-weight="bold">'
	for entry in [[20, 34, "HEAD / HAIR"], [650, 32, "SHOES"], [840, 570, "HANDS"], [16, 570, "TORSO / ARMS"], [680, 800, "TROUSERS"], [260, 715, "COLLAR"], [270, 195, "FACE"]]:
		labels += '<text x="%d" y="%d">%s</text>' % entry
	labels += '</g>'
	write_file(directory + "/uv-regions.svg", start + regions + linework + labels + '</svg>')
	for name in ["uv-wireframe", "uv-regions"]:
		var preview := Image.new()
		assert(preview.load_svg_from_string(FileAccess.get_file_as_string(directory + "/" + name + ".svg")) == OK)
		assert(preview.save_png(directory + "/" + name + ".png") == OK)
	var blank := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
	blank.fill(Color.TRANSPARENT)
	assert(blank.save_png(directory + "/clothing-blank.png") == OK)
