extends SceneTree
## Bake sunlit cumulus into a cylindrical strip. R = coverage, G = premultiplied light.
const W := 4096
const H := 896
var rng := RandomNumberGenerator.new()
var field := FastNoiseLite.new()
var atlas := Image.create_empty(W,H,false,Image.FORMAT_RG8)

func cloud(cx: int, base: int, radius: float) -> void:
	var lobes: Array[Vector4] = []
	var rise := rng.randf_range(.68,1.13)
	var peak := rng.randf_range(-.45,.45)
	for i in 18:
		var x := rng.randf_range(-.88,.88)
		var r := rng.randf_range(.18,.39)*(1.-.48*absf(x))
		var y := rng.randf_range(.04,.41)*(1.-absf(x))
		if i == 0:
			x = peak
			r = rng.randf_range(.26,.42)
			y = .34
		lobes.append(Vector4(x,y,r,rng.randf_range(.0,.23)))
	var sun := cos(TAU*cx/W-2.23)
	for py in range(-ceili(radius*.32),ceili(radius*.92)):
		var row := base+py
		if row < 0 or row >= H: continue
		for px in range(-ceili(radius*1.3),ceili(radius*1.3)):
			var col := posmod(cx+px,W)
			var n := field.get_noise_2d(cx+px,row)
			var x := px/radius + n*.053
			var y := py/(radius*rise) + field.get_noise_2d(row,cx+px)*.052
			if y < -.21: continue
			var front := -1.
			var shade := 0.
			var edge := -1.
			for l in lobes:
				var dx := (x-l.x)/l.z
				var dy := (y-l.y)/l.z
				var d := 1.-dx*dx-dy*dy
				edge = maxf(edge,d*l.z)
				if d <= 0: continue
				var z := sqrt(d)
				var depth := l.w+l.z*z
				if depth > front:
					front = depth
					shade = .5+.32*dy+.23*dx*sun+.12*z
			if edge < -.04: continue
			var alpha := smoothstep(-.04,.055,edge)*smoothstep(-.20,.02,y)
			var value := clampf(.52*shade+.53*smoothstep(-.15,.55,y)+n*.104,0.,1.)
			var old := atlas.get_pixel(col,row)
			atlas.set_pixel(col,row,Color(alpha+old.r*(1.-alpha),alpha*value+old.g*(1.-alpha),0))
func _initialize() -> void:
	rng.seed = 915
	field.frequency = .048
	field.fractal_octaves = 4
	for band in 3:
		var count: int = [13,11,7][band]
		for i in count:
			var cx := roundi((i+rng.randf_range(.02,.96))*W/count)
			var base := int([38,99,325][band])+rng.randi_range(0,[55,109,206][band])
			var r := rng.randf_range(.62,1.15)*float([53,123,181][band])
			cloud(cx,base,r)
	atlas.generate_mipmaps()
	quit(ResourceSaver.save(ImageTexture.create_from_image(atlas),"res://assets/kangaroo/outback_clouds.res",ResourceSaver.FLAG_COMPRESS))
