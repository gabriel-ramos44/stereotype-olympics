extends SceneTree
## Run with the graphical Godot binary: --script tools/bake_india_gi.gd -- /path/to/blender
## The sun remains dynamic. Only the receiving courtyard boxes need a second UV set.
const CACHE := "res://.godot/india-gi"
const SIZE := 512
const OUTPUT := "res://assets/environment/india_gi.res"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var result := bake()
	# Release the temporary renderer resources before shutting down the GL context.
	await process_frame
	await process_frame
	quit(result)

func bake() -> int:
	var court: Node3D = load("res://scenes/courtyard_blockout.tscn").instantiate()
	var data := LightmapGIData.new()
	var cursor := Vector2i(2,2)
	var row := 0
	var charts := []
	var triangles := PackedVector3Array()
	var sun := Vector3.ZERO
	for child in court.get_children():
		if child is DirectionalLight3D and child.shadow_enabled:
			sun = child.basis.z
	for node in court.find_children("*","MeshInstance3D",true,false):
		if not node.mesh or node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var pose: Transform3D = node.transform
		var parent := node.get_parent()
		while parent != court:
			pose = parent.transform * pose
			parent = parent.get_parent()
		triangles.append_array(pose * node.mesh.get_faces())
		if not node.get_parent() is StaticBody3D or not node.mesh is BoxMesh:
			continue
		var mesh: BoxMesh = node.mesh
		assert(mesh.add_uv2 and mesh.uv2_padding >= 4)
		var size := mesh.get_lightmap_size_hint()
		if cursor.x+size.x+2 > SIZE:
			cursor = Vector2i(2,cursor.y+row+4)
			row = 0
		assert(cursor.y+size.y+2 <= SIZE)
		var rect := Rect2(Vector2(cursor)/SIZE,Vector2(size)/SIZE)
		data.add_user(NodePath("../"+str(court.get_path_to(node))),rect,0,-1)
		var arrays := mesh.get_mesh_arrays()
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var points: PackedVector3Array = pose * arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var faces := {}
		for i in points.size():
			var n := (pose.basis*normals[i]).round()
			if not faces.has(n): faces[n] = []
			var p := Vector2(cursor)+uv[i]*Vector2(size)
			faces[n].append([p.x,p.y,points[i].x,points[i].y,points[i].z])
		for n: Vector3 in faces:
			if n.y < 0 or (node.get_parent().name == &"Floor" and n.y < 1): continue
			charts.append([[n.x,n.y,n.z],faces[n]])
		cursor.x += size.x+4
		row = maxi(row,size.y)
	court.free()
	var args := OS.get_cmdline_user_args()
	if not args.has("--repack"):
		var file := FileAccess.open(CACHE+".json",FileAccess.WRITE)
		file.store_string(JSON.stringify([SIZE,[sun.x,sun.y,sun.z],charts]))
		file.close()
		file = FileAccess.open(CACHE+".tri",FileAccess.WRITE)
		file.store_buffer(triangles.to_byte_array())
		file.close()
		var log := []
		var path := ProjectSettings.globalize_path("res://tools/india_gi.py")
		var code := OS.execute(args[0] if args.size() else "blender",["-b","--factory-startup","--offline-mode","--python-exit-code","1","--python",path],log,true)
		print(log)
		if code != OK:
			return 1
	var pixels := FileAccess.get_file_as_bytes(CACHE+".rgb")
	assert(pixels.size()==SIZE*SIZE*6)
	var img := Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RGBH,pixels)
	var texture := Texture2DArray.new()
	var err := texture.create_from_images([img])
	if err != OK:
		return err
	data.lightmap_textures = [texture]
	data.uses_spherical_harmonics = false
	print("Baked receivers: ",data.get_user_count())
	return ResourceSaver.save(data,OUTPUT,ResourceSaver.FLAG_COMPRESS)
