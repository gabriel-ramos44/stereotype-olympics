extends SceneTree
## Copies every Cinevva clip and its original skeleton out of the old character model.
## The old rest pose is kept because the finger limits are measured from it.
const SOURCE := "res://assets/reanimated-char/character-medium.glb"
const OUTPUT := "res://assets/characters/animation_rig.scn"

func _initialize() -> void:
	var rig: Node = load(SOURCE).instantiate()
	for mesh in rig.find_children("*","MeshInstance3D",true,false):
		mesh.free()
	rig.scene_file_path = ""
	var player: AnimationPlayer = rig.get_node("AnimationPlayer")
	var library: AnimationLibrary = player.get_animation_library("").duplicate(true)
	player.remove_animation_library("")
	player.add_animation_library("",library)
	var packed := PackedScene.new()
	assert(packed.pack(rig) == OK)
	assert(ResourceSaver.save(packed,OUTPUT,ResourceSaver.FLAG_COMPRESS) == OK)
	rig.free()
	verify()
	quit()

func verify() -> void:
	var old: Node = load(SOURCE).instantiate()
	var fresh: Node = ResourceLoader.load(OUTPUT,"",ResourceLoader.CACHE_MODE_IGNORE).instantiate()
	assert(fresh.find_children("*","MeshInstance3D",true,false).is_empty())
	var before: AnimationPlayer = old.get_node("AnimationPlayer")
	var after: AnimationPlayer = fresh.get_node("AnimationPlayer")
	assert(before.get_animation_list() == after.get_animation_list())
	for clip in before.get_animation_list():
		var a := before.get_animation(clip)
		var b := after.get_animation(clip)
		assert(a.length == b.length and a.loop_mode == b.loop_mode and a.get_track_count() == b.get_track_count(),clip)
		for track in a.get_track_count():
			assert(a.track_get_path(track) == b.track_get_path(track) and a.track_get_type(track) == b.track_get_type(track),clip)
			assert(a.track_get_key_count(track) == b.track_get_key_count(track),clip)
			for key in a.track_get_key_count(track):
				assert(a.track_get_key_time(track,key) == b.track_get_key_time(track,key),clip)
				assert(a.track_get_key_value(track,key) == b.track_get_key_value(track,key),clip)
	var bones: Skeleton3D = old.get_node("Scene/Root/Skeleton3D")
	var copied: Skeleton3D = fresh.get_node("Scene/Root/Skeleton3D")
	assert(bones.get_bone_count() == copied.get_bone_count())
	for i in bones.get_bone_count():
		assert(bones.get_bone_name(i) == copied.get_bone_name(i) and bones.get_bone_rest(i) == copied.get_bone_rest(i))
	print("RIG ",after.get_animation_list().size()," clips, ",copied.get_bone_count()," bones, identical to the source")
	old.free()
	fresh.free()
