extends SceneTree
const ROOT := "res://assets/characters/"
const Fit = preload("res://tools/characters/fit.gd")
const HAIR := {"quiff":"surfer15","side_part":"explorer15"}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Expected -- <id> [inspect]")
		quit(1)
		return
	build(args[0])

func build(id: String) -> void:
	if not id.is_valid_identifier():
		quit(1)
		return
	var recipe := "res://tools/characters/"+id+".json"
	var cfg = JSON.parse_string(FileAccess.get_file_as_string(recipe)) if FileAccess.file_exists(recipe) else {}
	if not cfg is Dictionary:
		quit(1)
		return
	var inspect := OS.get_cmdline_user_args().has("inspect")
	var profile := str(cfg.get("profile","fit" if inspect else ""))
	var paint := str(cfg.get("paint",id))
	var hair := str(HAIR.get(cfg.get("hair",""),cfg.get("hair","")))
	if not profile.is_valid_identifier() or not paint.is_valid_identifier() or not hair.is_valid_identifier() and not inspect:
		push_error("Invalid profile, paint or hair in "+recipe)
		quit(1)
		return
	var script = load("res://tools/characters/"+profile+".gd")
	var fit: Fit = script.new() if script else null
	if not fit or not fit.read_glb(str(cfg.get("source",ROOT+id+"_source.glb")),cfg):
		push_error("Cannot import "+id)
		quit(1)
		return
	if inspect:
		quit()
		return
	var painter = load("res://tools/"+paint+"_textures.gd")
	var style = load("res://tools/"+hair+"_hair.gd")
	if not painter or not style:
		quit(1)
		return
	var brush = painter.new()
	brush.textiles = cfg.get("textiles",{})
	if paint=="plain":
		brush.colors = cfg.get("colors",{})
	var outfit := fit.bake(style.new(),brush,Color(cfg.get("hair_tint","ffffff")))
	var hair_mat := outfit.hair.surface_get_material(0) as ShaderMaterial
	var tone := Color(cfg.get("hair_tint","ffffff"))
	hair_mat.set_shader_parameter("root_color",tone.darkened(0.42))
	hair_mat.set_shader_parameter("tip_color",tone.lightened(0.24))
	for key in cfg.get("hair_material",{}):
		var value = cfg.hair_material[key]
		hair_mat.set_shader_parameter(key,Color(value) if key.ends_with("_color") else float(value))
	var out := ROOT+"appearances/"+id+".res"
	var err := ResourceSaver.save(outfit,out,ResourceSaver.FLAG_COMPRESS)
	var scene := ROOT+id+".tscn"
	if err==OK and not FileAccess.file_exists(scene):
		var file := FileAccess.open(scene,FileAccess.WRITE)
		if not file:
			quit(1)
			return
		file.store_string('[gd_scene load_steps=3 format=3]\n[ext_resource type="PackedScene" path="res://assets/characters/base15.scn" id="1"]\n[ext_resource type="Resource" path="%s" id="2"]\n[node name="%s" instance=ExtResource("1")]\nappearance = ExtResource("2")\n' % [out,id])
		file.close()
	if err==OK:
		print("BUILT ",id)
	quit(err)



