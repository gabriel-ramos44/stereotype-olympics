extends RefCounted
## Immutable catalog loaded once. Selection is stable across replay and unrelated to teams.
const Appearance = preload("res://scripts/characters/character_appearance.gd")
const PATH := "res://assets/characters/catalog.json"
static var _data: Dictionary = {}
static var _resources: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		assert(parsed is Dictionary, "Invalid character catalog JSON")
		_data = parsed
	return _data.duplicate(true)

static func appearance(id: String) -> Appearance:
	if not _resources.has(id):
		var catalog := data()
		var entries: Dictionary = catalog.appearances
		# A modular-only character has no legacy texture preset.
		if not entries.has(id) and catalog.variant_sets.has(id):
			return variant(id,"original",true)
		assert(entries.has(id), "Unknown appearance: " + id)
		_resources[id] = load(entries[id].resource)
		assert(_resources[id] is Appearance, "Invalid appearance resource: " + id)
	return _resources[id]

static func for_slot(game: String, slot: int, role := "playable", team_size := 1) -> Appearance:
	var entry: Dictionary = data().games[game]
	if role == "playable" and entry.has("paired_hairstyles"):
		# Static previews use a stable draw. Matches draw the whole roster together.
		return paired_roster(game, 6, 1)[posmod(slot,6)]
	var pool: Array = entry.playable if role == "playable" else entry.npcs[role]
	assert(not pool.is_empty(), "Empty character pool: " + game + "/" + role)
	if role == "playable" and team_size == 3 and entry.has("slot_order_3v3"):
		slot = entry.slot_order_3v3[posmod(slot,6)]
	var id: String = pool[posmod(slot,pool.size())]
	if role == "playable" and entry.get("use_variants",false) and _data.variant_sets.has(id):
		var palettes: Array = _data.variant_sets[id].palettes
		return variant(id,palettes[posmod(floori(float(slot)/pool.size()),palettes.size())].id,entry.get("use_base15",false))
	return appearance(id)

const Base15 = preload("res://scripts/characters/base15_appearance.gd")

static var _variants: Dictionary[String,Appearance] = {}

static func variant(id: String, palette_id: String, base15 := false) -> Appearance:
	var key := "%s/%s/%s" % [id,palette_id,base15]
	if _variants.has(key):
		return _variants[key]
	var group: Dictionary = data().variant_sets[id]
	var source: Appearance = load(group.base15) if base15 else appearance(id)
	if palette_id == "original":
		_variants[key] = source
		return source
	var palette: Dictionary = {}
	for option in group.palettes:
		if option.id == palette_id:
			palette = option
			break
	assert(not palette.is_empty(),"Unknown palette "+key)
	var look := source.duplicate(false) as Appearance
	look.variant_id = palette_id
	if palette.has("tint"):
		look.portrait_fabric_tint = Color(palette.tint)
	if palette.has("fabric"):
		look.variant_fabric = Color(palette.fabric)
		look.variant_flower = Color(palette.flower)
		look.variant_shorts = Color(palette.shorts)
	if palette.has("hair"):
		var mesh: Mesh = (look as Base15).hair if base15 else look.portrait_hair
		look.variant_hair = mesh.surface_get_material(0).duplicate() as ShaderMaterial
		var hair_color := Color(palette.hair)
		look.brow_tint = hair_color.lerp(Color.WHITE,0.22)
		if base15:
			look.variant_hair.set_shader_parameter("root_color",hair_color.darkened(0.42))
			look.variant_hair.set_shader_parameter("tip_color",Color(palette.hair_tip) if palette.has("hair_tip") else hair_color.lightened(0.24))
			if palette.has("hair_gloss"):
				look.variant_hair.set_shader_parameter("gloss_strength",palette.hair_gloss)
			look.variant_hair.set_shader_parameter("shine_color",hair_color.lightened(0.68))
		look.variant_hair.set_shader_parameter("tint",hair_color)
	if palette.has("brow"):
		look.brow_tint = Color(palette.brow)/(look as Base15).face_identity.brow_color
	if base15:
		var dressed := look as Base15
		if palette.has("skin_gain"):
			var gain: Array = palette.skin_gain
			dressed.skin_gain = Vector3(gain[0],gain[1],gain[2])
		dressed.part_materials = {}
		if look.variant_hair:
			dressed.part_materials["Hair"] = look.variant_hair
		var pieces := dressed.parts()
		var tints: Dictionary = palette.get("part_tints",{})
		# Garments that also show painted skin.
		var bare: Array = palette.get("bare_parts",[])
		var labels: Array = ["Shirt","Shorts"] if tints.is_empty() else tints.keys()
		for label in bare:
			if label not in labels:
				labels.append(label)
		for label in labels:
			if not pieces.has(label):
				continue
			var mat := pieces[label].surface_get_material(0).duplicate() as ShaderMaterial
			var tint := look.portrait_fabric_tint
			if tints.has(label):
				var rgb: Array = tints[label]
				tint = Color(rgb[0],rgb[1],rgb[2])
			mat.set_shader_parameter("cloth_tint",tint)
			if label=="Shirt" and palette.has("vest_tint"):
				var vest: Array = palette.vest_tint
				mat.set_shader_parameter("vest_enabled",true)
				mat.set_shader_parameter("vest_tint",Color(vest[0],vest[1],vest[2]))
			if label in bare:
				mat.set_shader_parameter("bare_gain",dressed.skin_gain)
			mat.set_shader_parameter("print_enabled",palette.has("fabric"))
			mat.set_shader_parameter("solid",label=="Shorts")
			mat.set_shader_parameter("variant_fabric",look.variant_fabric)
			mat.set_shader_parameter("variant_flower",look.variant_flower)
			mat.set_shader_parameter("variant_shorts",look.variant_shorts)
			dressed.part_materials[label] = mat
	_variants[key] = look
	return look




static func icon_path(id: String, palette: String, hairstyle: String) -> String:
	var styles: Dictionary = data().variant_sets[id].hairstyles
	var suffix := "" if styles[hairstyle] == id else "_"+hairstyle
	return "res://assets/characters/appearances/%s_%s%s_icon.res" % [id,palette,suffix]

# Hair swaps reuse the outfit's meshes and immutable palette materials.
static func styled(id: String, palette: String, hairstyle: String, with_icon := true) -> Base15:
	var key := "%s/%s/hair/%s" % [id,palette,hairstyle]
	if with_icon and _variants.has(key):
		return _variants[key] as Base15
	var groups: Dictionary = data().variant_sets
	var donor: String = groups[id].hairstyles[hairstyle]
	var outfit := variant(id,palette,true) as Base15
	var look := outfit.duplicate(false) as Base15
	look.variant_id = palette
	look.skin_gain = outfit.skin_gain
	look.part_materials = outfit.part_materials.duplicate()
	var hairstyle_source := load(groups[donor].base15) as Base15
	look.hair = hairstyle_source.hair
	# These compatible looks share skin tone and UVs. Scalp shadows follow the fringe.
	look.skin_texture = hairstyle_source.skin_texture
	look.clean_face_texture = hairstyle_source.clean_face_texture
	if with_icon:
		look.hud_portrait = load(icon_path(id,palette,hairstyle))
		_variants[key] = look
	return look

# Draw without repeating a look. Every character appears before any returns in
# another palette.
static func varied_roster(game: String, count: int, draw_seed: int) -> Array[Appearance]:
	var catalog := data()
	var ids: Array = catalog.games[game].playable
	var rng := RandomNumberGenerator.new()
	rng.seed = draw_seed
	var result: Array[Appearance] = []
	while result.size() < count:
		var before := result.size()
		shuffle(ids,rng)
		for id: String in ids:
			var palettes: Array = catalog.variant_sets[id].palettes
			if result.size() < count and not palettes.is_empty():
				result.append(variant(id,palettes.pop_at(rng.randi_range(0,palettes.size()-1)).id,true))
		assert(result.size() > before, "Not enough looks for " + game)
	return result

static func shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for i in range(items.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var item: Variant = items[i]
		items[i] = items[j]
		items[j] = item

# Draw opposite outfit/hair pairs. Use all four silhouettes before repeating
# either pair, then use a different colour for each repeated silhouette.
static func paired_roster(game: String, count: int, draw_seed: int) -> Array[Appearance]:
	var catalog := data()
	var entry: Dictionary = catalog.games[game]
	var rng := RandomNumberGenerator.new()
	rng.seed = draw_seed
	var outfits: Array = entry.playable
	var styles: Array = entry.paired_hairstyles
	assert(outfits.size()==2 and styles.size()==2 and count<=6)
	if rng.randi_range(0,1):
		outfits.reverse()
	# For five players give the extra seat to the outfit with three colours.
	var swap_pairs: bool = count == 5 and catalog.variant_sets[outfits[0]].palettes.size() < catalog.variant_sets[outfits[1]].palettes.size()
	if swap_pairs:
		outfits.reverse()
	if rng.randi_range(0,1):
		styles.reverse()
	var result: Array[Appearance] = []
	result.resize(count)
	for side in 2:
		var id: String = outfits[side]
		var colours: Array = catalog.variant_sets[id].palettes
		assert(colours.size()>=2)
		for turn in 3:
			var seat := 2*turn+side
			if seat >= count:
				break
			# Draw without replacement until this outfit runs out of colours.
			var index := rng.randi_range(turn,colours.size()-1) if turn<colours.size() else 1
			var palette: Dictionary = colours[index]
			if turn<colours.size():
				colours[index] = colours[turn]
				colours[turn] = palette
			var hair: String = styles[(side+turn)%2]
			if swap_pairs and seat < 4:
				seat = 2*turn + (1-side)
			result[seat] = styled(id,palette.id,hair)
	return result
