extends SceneTree
## Bake the original stone pattern and its bevels with --headless --script tools/bake_india_paving.gd.
const DIR := "res://assets/freestylized_textures/ground_tiles_12_1k/ground_tiles_12_"
const DEST := "res://assets/environment/india_paving.res"

func _initialize() -> void:
	var height: Image = load(DIR+"height_1k.png").get_image()
	var ambient: Image = load(DIR+"ambientOcclusion_1k.png").get_image()
	var paint: Image = load(DIR+"baseColor_1k.png").get_image()
	for image in [height,ambient,paint]:
		if image.is_compressed():
			image.decompress()
	var size := height.get_size()
	var noise := FastNoiseLite.new()
	noise.seed = 3427
	noise.frequency = 0.053
	noise.fractal_octaves = 5
	noise.fractal_gain = .64
	var pores := noise.get_seamless_image(size.x,size.y)
	var data := Image.create_empty(size.x,size.y,false,Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var rgb := paint.get_pixel(x,y)
			var rock := 1.0-smoothstep(.167,.212,rgb.r-rgb.g)
			data.set_pixel(x,y,Color(rock,height.get_pixel(x,y).r,ambient.get_pixel(x,y).r,pores.get_pixel(x,y).r))
	data.generate_mipmaps()
	quit(ResourceSaver.save(ImageTexture.create_from_image(data),DEST,ResourceSaver.FLAG_COMPRESS))
