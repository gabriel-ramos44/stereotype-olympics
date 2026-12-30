extends SceneTree
## Offline preparation of AI source atlases; never runs in gameplay.
func _initialize() -> void:
	for id in ["indian_hero", "australian_surfer", "australian_outback", "japanese_center_part", "vietnamese_worker", "vietnamese_commuter", "british_arab_curly", "british_muslim_cap"]:
		var directory: String = "res://assets/characters/generated/" + id
		var filename := "/body-hair-v2.png" if id.begins_with("australian_") else "/source.png"
		var source := Image.load_from_file(directory + filename)
		assert(source != null and source.get_width() == source.get_height())
		source.convert(Image.FORMAT_RGBA8)
		source.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
		var body := Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
		body.fill(source.get_pixel(940, 650))
		# Keep only head and hands. Clothing is supplied by an independent RGBA layer.
		body.blit_rect(source, Rect2i(0, 0, 640, 488), Vector2i.ZERO)
		body.blit_rect(source, Rect2i(824, 133, 200, 630), Vector2i(824, 133))
		body.blit_rect(source, Rect2i(614, 524, 210, 239), Vector2i(614, 524))
		assert(body.save_png(directory + "/body.png") == OK)
	print("Catalog body bases prepared.")
	quit()
