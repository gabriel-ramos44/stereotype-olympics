extends SceneTree
## Final step after tailoring, hair and footwear. Pass -- /path/to/blender.
const BASE = preload("res://assets/reanimated-char/character-medium.glb")
const CACHE := "res://.godot/character-ao.json"

func _initialize() -> void:
	var model := BASE.instantiate()
	var body: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var head := Transform3D.IDENTITY
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"Head":
			head = body.skin.get_bind_pose(i).affine_inverse()
	model.free()
	assert(head != Transform3D.IDENTITY)
	var args := OS.get_cmdline_user_args()
	var subway := args.has("--subway")
	var roster := ["japanese_male_shirt","japanese_center_part","japanese_female"] if subway else ["japanese_male", "indian_hero", "australian_surfer"]
	var india := args.has("--india")
	if args.has("--outback"):
		roster = ["australian_outback"]
	if india:
		roster = ["indian_male"]
		# Same long-sleeved cut, independent occlusion under the short crop.
		var folder := "res://assets/characters/outfits/formal_shirt/"
		var detail_error := preload("res://tools/garment_bands.gd").save_detail("white",folder+"white_detail.res")
		if detail_error != OK:
			quit(detail_error)
			return
		var copy_error := DirAccess.copy_absolute(folder+"tailored.res",folder+"white.res")
		if copy_error != OK:
			quit(copy_error)
			return
	for id in roster:
		var look = load("res://assets/characters/appearances/"+id+".tres")
		var meshes := [look.portrait_outfit_mesh, look.portrait_hair, look.portrait_footwear]
		var parts := []
		for mesh: ArrayMesh in meshes:
			var arrays := mesh.surface_get_arrays(0)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var rows := []
			for i in points.size():
				var p := points[i]
				var n := normals[i]
				if mesh == look.portrait_hair:
					p = head*p
					n = (head.basis*n).normalized()
				rows.append([p.x,p.y,p.z,n.x,n.y,n.z])
			parts.append([rows,arrays[Mesh.ARRAY_INDEX]])
		var file := FileAccess.open(CACHE,FileAccess.WRITE)
		file.store_string(JSON.stringify(parts))
		file.close()
		var log := []
		var script := ProjectSettings.globalize_path("res://tools/character_ao.py")
		if OS.execute(args[0] if args.size() else "blender",["-b","--factory-startup","--offline-mode","--python-exit-code","1","--python",script],log,true) != 0:
			push_error(str(log))
			quit(1)
			return
		var result: Array = JSON.parse_string(FileAccess.get_file_as_string(CACHE))
		for part in meshes.size():
			if india and part == 2:
				continue # Trainers already baked for the kurta.
			# Shared shoes and side part already have AO from the suit.
			if subway and (part == 2 or (part == 1 and id == "japanese_male_shirt")):
				continue
			var err := store_visibility(meshes[part],part,result[part])
			if err != OK:
				quit(err)
				return
		print("Baked ",id)
	quit()

func store_visibility(mesh: ArrayMesh, part: int, values: Array) -> Error:
	var arrays := mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	if colors.size() != values.size():
		return ERR_INVALID_DATA
	if part == 2:
		var uv := PackedVector2Array()
		for amount in values:
			uv.append(Vector2(amount,0))
		arrays[Mesh.ARRAY_TEX_UV2] = uv
	else:
		for i in colors.size():
			# Hair stores grayscale in red and blue. Preserve the strand phase in alpha.
			colors[i].g = (colors[i].r if part == 1 else 1.0)-values[i]
		arrays[Mesh.ARRAY_COLOR] = colors
	var baked := ArrayMesh.new()
	baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	baked.surface_set_material(0,mesh.surface_get_material(0))
	return ResourceSaver.save(baked,mesh.resource_path,ResourceSaver.FLAG_COMPRESS)
