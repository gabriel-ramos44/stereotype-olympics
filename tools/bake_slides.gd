extends SceneTree
## Convert the Blender output to a single skinned pair, using the body bind order.
func _initialize() -> void:
	var model := preload("res://assets/reanimated-char/character-medium.glb").instantiate()
	var body: MeshInstance3D = model.find_children("*","MeshInstance3D",true,false)[0]
	var binds := {}
	for i in body.skin.get_bind_count():
		binds[String(body.skin.get_bind_name(i))] = i
	var file := "bush_boots.json" if OS.get_cmdline_user_args().has("--outback") else "slides.json"
	var pairs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://.godot/"+file))
	model.free()
	for style in pairs:
		var result := bake_pair(style,pairs[style],binds)
		if result != OK:
			quit(result)
			return
	quit()

func bake_pair(style: String, parts: Array, binds: Dictionary) -> Error:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offset := 0
	for side in ["Left","Right"]:
		for part in parts:
			var skin: bool = part.label in ["Foot","Toe"]
			var leather: bool = style == "oxfords" and part.label == "Upper"
			var tint := Color(part.color)
			tint.a = 0.32 if leather else (0.82 if part.label == "Lace" else 0.61)
			surface.set_color(tint)
			surface.set_uv(Vector2(float(skin),float(leather)))
			surface.set_bones(PackedInt32Array([binds[side+"Foot"],binds[side+"Leg"],0,0]))
			for v in part.vertices:
				# Match the shared ankle's transition to the shin. Soles stay rigid.
				var shin := 0.65*smoothstep(0.225,0.295,float(v[1])) if skin else 0.0
				if style == "bush_boots":
					shin = smoothstep(.20,.35,float(v[1]))
				surface.set_weights(PackedFloat32Array([1.0-shin,shin,0,0]))
				var p := Vector3(v[0] if side=="Left" else -v[0],v[1],v[2])
				p.x -= signf(p.x)*0.017*shin
				surface.add_vertex(preload("res://tools/build_portrait_meshes.gd").shape_foot(p))
			if side == "Right":
				part.indices.reverse()
			for index in part.indices:
				surface.add_index(offset+int(index))
			offset += part.vertices.size()
	surface.generate_normals()
	var mesh := surface.commit()
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/ui/footwear.gdshader")
	mesh.surface_set_material(0,material)
	print(style," triangles: ",mesh.surface_get_array_index_len(0)/3)
	return ResourceSaver.save(mesh,"res://assets/characters/portraits/"+style+".res",ResourceSaver.FLAG_COMPRESS)
