extends SceneTree
## Offline 1K derivatives; originals stay intact in assets/textures.
func _initialize() -> void:
	var root := "res://assets/textures/"
	var output := root + "street/"
	DirAccess.make_dir_recursive_absolute(output)
	var sets := {
		"pavement": ["square_cobblestone_1k.blend/textures/square_cobblestone", ["_diff_1k.jpg", "_nor_gl_1k.exr", "_rough_1k.exr"]],
		"asphalt": ["Asphalt_01/JPEG/Asphalt_01/Asphalt_01", ["_basecolor.jpg", "_normalogl.jpg", "_roughness.jpg"]],
		"terracotta": ["Materials_Stylized_BricksAndPavement/JPEG/Stylized_Tiles_Red_01/Stylized_Tiles_Red_01", ["_basecolor.jpg", "_normalogl.jpg", "_roughness.jpg"]]}
	for key in sets:
		for i in 3:
			var suffix: String = ["albedo", "normal", "roughness"][i]
			var destination: String = output + key + "_" + suffix + ".png"
			var source: String = root + sets[key][0] + sets[key][1][i]
			# These EXRs use DWA compression, unsupported by this Godot importer.
			if source.ends_with(".exr"):
				var result := OS.execute("ffmpeg", PackedStringArray(["-v", "error", "-y", "-i", ProjectSettings.globalize_path(source), "-frames:v", "1", "-pix_fmt", "rgb24", ProjectSettings.globalize_path(destination)]))
				assert(result == 0, "FFmpeg is required to decode the source DWA EXRs")
				source = destination
			var image := Image.load_from_file(source)
			if image == null:
				quit(1)
				return
			if image.is_compressed():
				image.decompress()
			image.convert(Image.FORMAT_RGB8)
			image.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
			assert(image.save_png(destination) == OK)
	print("Built nine 1K street textures")
	quit()
