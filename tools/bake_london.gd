extends SceneTree
## Run after tools/sculpt_london.py. Retain the shared shader and mesh-local glazing.
const OUTPUT := "res://assets/environment/knife_step/"

func _initialize() -> void:
	var models: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://.godot/london.json"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	for id in models:
		if OS.get_cmdline_user_args().has("--bus-only") and id != "omnibus":
			continue
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v in models[id][0]:
			tool.set_normal(Vector3(v[3],v[4],v[5]))
			tool.set_color(Color(v[6]))
			tool.set_uv(Vector2(v[7],v[8]))
			tool.add_vertex(Vector3(v[0],v[1],v[2]))
		for idx in models[id][1]:
			tool.add_index(int(idx))
		var mesh := tool.commit()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scripts/prototypes/knife_step/london_enamel.gdshader")
		mesh.surface_set_material(0,mat)
		print(id," triangles: ",mesh.surface_get_array_index_len(0)/3," bounds: ",mesh.get_aabb())
		var error := ResourceSaver.save(mesh,OUTPUT+id+".res",ResourceSaver.FLAG_COMPRESS)
		if error != OK:
			quit(error)
			return
	quit()
