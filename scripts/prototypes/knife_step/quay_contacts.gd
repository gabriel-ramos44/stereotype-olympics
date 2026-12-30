extends Node
## Static visibility is rasterized once per layout. Only the moving contacts
## need positions from the match; all shading stays on the receiving surfaces.
const SIZE := 512
const CAPACITY := 6
var fighters: Array[CharacterBody3D]
var receivers: Array[ShaderMaterial]
var feet := PackedVector3Array()

static func floor_mask(footprints: Array[Rect2], bounds: Vector2) -> Texture2D:
	var image := Image.create(SIZE,SIZE,false,Image.FORMAT_L8)
	image.fill(Color.WHITE)
	var spacing := 2.0*bounds/SIZE
	for box in footprints:
		var area := box.grow(1.5)
		var start := Vector2i(((area.position+bounds)/spacing).floor())
		var end := Vector2i(((area.end+bounds)/spacing).ceil())
		for y in range(maxi(0,start.y),mini(SIZE,end.y)):
			for x in range(maxi(0,start.x),mini(SIZE,end.x)):
				var p := (Vector2(x,y)+Vector2.ONE*0.5)*spacing-bounds
				var d := p.distance_to(p.clamp(box.position,box.end))
				var contact := 0.43*exp(-15.0*d)+0.36*exp(-3.0*d)
				image.set_pixel(x,y,Color.WHITE*minf(image.get_pixel(x,y).r,1.0-contact))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func bind(actors: Array[CharacterBody3D], materials: Array[ShaderMaterial]) -> void:
	fighters = actors
	receivers = materials
	assert(fighters.size() <= CAPACITY)
	feet.resize(CAPACITY)
	feet.fill(Vector3.DOWN*100.0)
	for mat in receivers:
		mat.set_shader_parameter("fighter_count",fighters.size())
	_sync()

func _process(_delta: float) -> void:
	_sync()

func _sync() -> void:
	var changed := false
	for i in fighters.size():
		var actor := fighters[i]
		var point := actor.global_position if actor.is_visible_in_tree() and actor.life > 0 else Vector3.DOWN*100.0
		if feet[i] != point:
			feet[i] = point
			changed = true
	if changed:
		for mat in receivers:
			mat.set_shader_parameter("feet",feet)
