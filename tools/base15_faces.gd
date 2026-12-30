extends RefCounted
## Offline vector masks. All layers share a 132 x 104 facial cell.
const Identity = preload("res://scripts/characters/face_identity.gd")
const CLOSED := '<path d="M-10 0 Q0 7 10 0" fill="none" stroke="white" stroke-width="3.4" stroke-linecap="round"/>'
const JOY := '<path d="M-10 3 Q0 -9 10 3" fill="none" stroke="white" stroke-width="4" stroke-linecap="round"/>'
const CROSS := '<path d="M-8 -7 L8 7 M8 -7 L-8 7" stroke="white" stroke-width="3.5" stroke-linecap="round"/>'

static func atlas(cells: Array[String]) -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="104">' % (132*cells.size())
	for i in cells.size():
		svg += '<g transform="translate(%d 0)">' % (132*i)+cells[i]+'</g>'
	var image := Image.new()
	var err := image.load_svg_from_string(svg+'</svg>',2.0)
	assert(err==OK)
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func configure(look: Resource, identity: Identity) -> void:
	# Outer brow, control, inner brow, vertical eye radius, eye tilt.
	var poses := [[12,15,18,7,0],[12,15,18,0,0],[18,3,14,0,0],
		[11,16,22,5,8],[14,4,12,0,0],[10,19,26,4,20],[12,1,9,10,0],
		[23,16,10,7,-9],[10,22,24,2,12],[18,1,7,11,-8],
		[21,15,15,3,-6],[14,2,11,0,0],[25,21,12,0,0]]
	if identity.neutral_brow.size()==3:
		for frame in [0,1]:
			for i in 3:
				poses[frame][i] = identity.neutral_brow[i]
	var eyes: Array[String] = []
	var brows: Array[String] = []
	for i in poses.size():
		var row: Array = poses[i]
		var eye := '<ellipse rx="9.5" ry="%d" fill="white" transform="rotate(%d)"/>' % [row[3],row[4]+identity.eye_tilt_degrees]
		match i:
			1,12: eye = CLOSED
			2: eye = CROSS
			4,11: eye = JOY
		var brow := '<path d="M17 %d Q31 %d 47 %d" stroke="white" stroke-width="%.2f" stroke-linecap="round" fill="none"/>' % (row.slice(0,3)+[5.6*identity.brow_thickness])
		var left := '<g transform="translate(33 38)">'+eye+'</g>'
		eyes.append(pair(left))
		brows.append(pair(brow))
	identity.brows = atlas(brows)
	look.face_identity = identity
	look.expression_atlas = atlas(eyes)
	look.atlas_columns = poses.size()
	look.extra_frames = PackedInt32Array([8,9,10,11,12])
	look.default_mouth_shapes = PackedInt32Array([0,0,3,0,6,5,4,1,5,3,2,7,1])
	# Keep the original six mouth drawings intact.
	var extra: Array[String] = [
		'<path d="M52 84 Q66 96 80 84" fill="none" stroke="#482115" stroke-width="3.2" stroke-linecap="round"/>',
		'<path d="M48 78 Q66 84 84 78 Q82 100 66 100 Q50 100 48 78" fill="#4c251c"/><path d="M52 81 Q66 85 80 81 L78 86 Q66 89 54 86Z" fill="#fff6e1"/><path d="M57 95 Q66 88 75 95 Q66 101 57 95" fill="#ff8a75"/>']
	var mouths := Image.create(8*264,208,false,Image.FORMAT_RGBA8)
	var shared: Image = look.mouth_atlas.get_image()
	shared.convert(Image.FORMAT_RGBA8)
	shared.resize(6*264,208,Image.INTERPOLATE_CUBIC)
	mouths.blit_rect(shared,Rect2i(Vector2i.ZERO,shared.get_size()),Vector2i.ZERO)
	mouths.blit_rect(atlas(extra).get_image(),Rect2i(0,0,528,208),Vector2i(1584,0))
	mouths.fix_alpha_edges()
	mouths.generate_mipmaps()
	look.mouth_atlas = ImageTexture.create_from_image(mouths)
	look.mouth_columns = 8
	look.mouth_frames = PackedInt32Array([0,1,2,3,4,5,6,7])

static func pair(left: String) -> String:
	return left+'<g transform="translate(132 0) scale(-1 1)">'+left+'</g>'
