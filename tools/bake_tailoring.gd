extends SceneTree
## Pass -- /path/to/blender or set BLENDER_BIN for the suit sculpt.
## Bake over the shared bind pose. UV2 retains seam distances during animation.
const BASE := preload("res://assets/characters/body.res")
const DIR := "res://assets/characters/outfits/"

func _initialize() -> void:
	var subway := OS.get_cmdline_user_args().has("--subway")
	var bush := OS.get_cmdline_user_args().has("--outback")
	var styles := ["shirt","blouse"] if subway else ["suit","beach"]
	if bush:
		styles = ["bush"]
	for style in styles:
		var beach: bool = style == "beach"
		var folder := "formal_shirt/" if style == "shirt" else "lavender_blouse/"
		var detail_path := "tropical_surf/detail.res" if beach else "suit_detail.res"
		if bush:
			folder = "outback_bush/"
		if subway or bush:
			detail_path = folder+"detail.res"
		var error := preload("res://tools/garment_bands.gd").save_detail(style,DIR+detail_path)
		if error != OK:
			quit(error)
			return
		var data := BASE.surface_get_arrays(0)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var cut := PackedVector2Array()
		for i in points.size():
			var p := points[i]
			var x := absf(p.x)
			cut.append(Vector2(x,p.y))
			if p.y > 2.57 or x > 1.32 or p.y < 0.24:
				continue
			if p.y < 1.46:
				var axis := Vector2(x-0.26,p.z).normalized()
				var lift := 0.021*smoothstep(0.24,0.39,p.y)
				if bush:
					lift = (.039+.016*cos(18*p.y))*smoothstep(.27,.42,p.y)
				if beach:
					lift = (0.05+0.033*(1.0-smoothstep(0.90,1.09,p.y)))*smoothstep(0.78,0.88,p.y)
				lift *= smoothstep(0.0,0.16,x)*(1.0-smoothstep(1.2,1.46,p.y))
				p.x += signf(p.x)*lift*axis.x
				p.z += lift*axis.y
			else:
				var arm := smoothstep(0.37,0.54,x)*smoothstep(1.98,2.17,p.y)
				var shoulder := smoothstep(0.27,0.47,x)*(1.0-smoothstep(0.49,0.72,x))
				var radial := Vector2(p.y-2.36+0.065*x,p.z-0.036).normalized()
				var sleeve := 0.016*(1.0-smoothstep(1.12,1.27,x))
				if beach:
					sleeve = (0.035+0.029*smoothstep(0.57,0.72,x))*(1.0-smoothstep(0.73,0.825,x))
				p.y += arm*radial.x*sleeve + shoulder*smoothstep(2.30,2.53,p.y)*(0.012 if beach else 0.036)
				p.z += arm*radial.y*sleeve
				var torso := (1.0-arm)*smoothstep(1.46,1.56,p.y)*(1.0-smoothstep(2.30,2.55,p.y))
				var fullness := (0.11 if beach else 0.045)+0.075*(1.0-smoothstep(1.58,1.90,p.y))
				p.x *= 1.0+torso*fullness
				p.z *= 1.0+torso*fullness
				var lapel := (2.14 if beach else 1.81)+x*(1.06 if beach else 2.65)
				var edge := 1.0-smoothstep(0.0,0.16,absf(p.y-lapel))
				p.z += smoothstep(0.12,0.24,p.z)*edge*(0.0 if subway or bush else 0.046)
			points[i] = p
		data[Mesh.ARRAY_VERTEX] = points
		data[Mesh.ARRAY_TEX_UV2] = cut
		preload("res://tools/garment_bands.gd").new().fit(data,style)
		if style == "suit" and not sculpt_suit(data):
			quit(1)
			return
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		var path := "tropical_surf/tailored.res" if beach else "suit.res"
		if subway or bush:
			path = folder+"tailored.res"
		# Identical tailoring, separate vertex AO under the center part.
		if style == "shirt":
			var copy_error := ResourceSaver.save(mesh,DIR+folder+"center.res",ResourceSaver.FLAG_COMPRESS)
			if copy_error != OK:
				quit(copy_error)
				return
		var result := ResourceSaver.save(mesh,DIR+path,ResourceSaver.FLAG_COMPRESS)
		if result != OK:
			quit(result)
			return
	quit()

func sculpt_suit(data: Array) -> bool:
	var args := OS.get_cmdline_user_args()
	var blender := OS.get_environment("BLENDER_BIN") if args.is_empty() else args[0]
	if blender.is_empty():
		blender = "blender"
	var rows := []
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = data[Mesh.ARRAY_TANGENT]
	for i in points.size():
		var p := points[i]
		var bind_y: float = data[Mesh.ARRAY_TEX_UV2][i].y
		if p.y < 0.37 or bind_y > 2.57 or absf(p.x) > 1.32:
			continue
		var n := normals[i]
		rows.append([i,p.x,p.y,p.z,n.x,n.y,n.z,tangents[4*i],tangents[4*i+1],tangents[4*i+2]])
	var file := FileAccess.open("res://.godot/suit-input.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(rows))
	file.close()
	var log := []
	var script := ProjectSettings.globalize_path("res://tools/sculpt_suit.py")
	if OS.execute(blender,["-b","--factory-startup","--offline-mode","--python-exit-code","1","--python",script],log,true) != 0:
		push_error("Suit bake requires Blender: "+str(log))
		return false
	var result = JSON.parse_string(FileAccess.get_file_as_string("res://.godot/suit-output.json"))
	if not result is Array or result.size() != rows.size():
		return false
	for row in result:
		var i := int(row[0])
		points[i] = Vector3(row[1],row[2],row[3])
		normals[i] = Vector3(row[4],row[5],row[6])
		for k in 3:
			tangents[4*i+k] = row[7+k]
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_TANGENT] = tangents
	return true
