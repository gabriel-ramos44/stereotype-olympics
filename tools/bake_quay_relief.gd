extends SceneTree
## Square Cobblestone by Sơn Nguyễn (Poly Haven, CC0). Rebuild with
## godot --headless --script tools/bake_quay_relief.gd
const SOURCE := "res://assets/textures/square_cobblestone_1k.blend/textures/square_cobblestone_disp_1k.png"
const OUTPUT := "res://assets/environment/knife_step/quay_relief.res"

func _initialize() -> void:
	var height: Image = load(SOURCE).get_image()
	if height.is_compressed():
		height.decompress()
	height.convert(Image.FORMAT_L8)
	# Tile before blurring so edges agree across repeating UVs.
	var size := height.get_width()
	var tiled := Image.create(3*size,3*size,false,Image.FORMAT_L8)
	for y in 3:
		for x in 3:
			tiled.blit_rect(height,Rect2i(0,0,size,size),Vector2i(x,y)*size)
	var broad := blur(tiled,size,32)
	var fine := blur(tiled,size,4)
	var packed := Image.create(size,size,false,Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var h := fine.get_pixel(x,y).r
			var dx := fine.get_pixel(posmod(x-3,size),y).r-fine.get_pixel((x+3)%size,y).r
			var dy := fine.get_pixel(x,posmod(y-3,size)).r-fine.get_pixel(x,(y+3)%size).r
			# Remove the slope of the original scan, keeping the individual stones.
			var local := h-broad.get_pixel(x,y).r
			var recess := smoothstep(0.007,0.082,-local)
			packed.set_pixel(x,y,Color(0.5+dx*2.9,0.5+dy*2.9,0.5+local*4.0,1.0-recess))
	packed.generate_mipmaps()
	quit(ResourceSaver.save(ImageTexture.create_from_image(packed),OUTPUT,ResourceSaver.FLAG_COMPRESS))

func blur(tiled: Image, size: int, factor: int) -> Image:
	var copy := tiled.duplicate() as Image
	copy.resize(3*size/factor,3*size/factor,Image.INTERPOLATE_TRILINEAR)
	copy.resize(3*size,3*size,Image.INTERPOLATE_CUBIC)
	return copy.get_region(Rect2i(size,size,size,size))
