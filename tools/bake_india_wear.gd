extends SceneTree

# Offline, seamless plaster detail. RG = slope, B = broken edges, A = grain.
const SIZE := 512

func noise_tile(frequency: float, octaves: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = 4827 + octaves
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	noise.fractal_gain = 0.57
	return noise.get_seamless_image(SIZE, SIZE, false, false, 0.15)

func _initialize() -> void:
	var chips := noise_tile(0.034, 5)
	var grit := noise_tile(0.27, 2)
	var tile := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var dx := grit.get_pixel((x+1)%SIZE,y).r - grit.get_pixel(posmod(x-1,SIZE),y).r
			var dy := grit.get_pixel(x,(y+1)%SIZE).r - grit.get_pixel(x,posmod(y-1,SIZE)).r
			tile.set_pixel(x,y,Color(0.5+dx*0.5,0.5+dy*0.5,chips.get_pixel(x,y).r,grit.get_pixel(x,y).r))
	tile.generate_mipmaps()
	var result := ResourceSaver.save(ImageTexture.create_from_image(tile),
		"res://assets/environment/india_wear.res", ResourceSaver.FLAG_COMPRESS)
	quit(result)
