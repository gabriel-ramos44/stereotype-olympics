extends SceneTree
const Catalog = preload("res://scripts/characters/character_catalog.gd")
const Pose = preload("res://scripts/characters/facial_pose.gd")

func _initialize() -> void:
	var data := Catalog.data()
	assert(data.schema_version == 1)
	for nation in data.nationalities:
		var faces := 0
		var clothes := 0
		for identity in data.identities.values():
			if identity.nationality == nation:
				faces += 1
			assert(ResourceLoader.exists(identity.body) and ResourceLoader.exists(identity.features))
		for outfit in data.outfits.values():
			if outfit.nationality == nation:
				clothes += 1
			assert(ResourceLoader.exists(outfit.texture))
		assert(faces >= 2 and clothes >= 2)
	for id in data.appearances:
		var entry: Dictionary = data.appearances[id]
		assert(data.identities.has(entry.identity) and data.outfits.has(entry.outfit))
		var appearance := Catalog.appearance(id)
		assert(appearance.skin_texture != null and appearance.clothing_texture != null)
		var a := Pose.new(appearance)
		var b := Pose.new(appearance)
		assert(a.material != b.material)
		for expression in 8:
			a.set_frame(appearance.expression_frame_for(expression))
		assert(b.material.get_shader_parameter("expression_frame") == appearance.neutral_frame)
		assert(a.material.get_shader_parameter("skin_texture") == b.material.get_shader_parameter("skin_texture"))
		if id in ["indian_hero", "australian_surfer", "australian_outback"]:
			var clothing := appearance.clothing_texture.get_image()
			var size := clothing.get_size()
			for point in [Vector2(0.3, 0.2), Vector2(0.9, 0.5)]:
				assert(clothing.get_pixelv(Vector2i(point * Vector2(size))).a < 0.01, "Clothing must not cover face or hands")
			for point in [Vector2(0.05, 0.6), Vector2(0.3, 0.9), Vector2(0.9, 0.9)]:
				assert(clothing.get_pixelv(Vector2i(point * Vector2(size))).a > 0.95, "Shirt, shoes and trousers need opaque coverage")
			if id.begins_with("australian_"):
				for point in [Vector2(0.7, 0.2), Vector2(0.9, 0.08), Vector2(0.618, 0.2)]:
					assert(clothing.get_pixelv(Vector2i(point * Vector2(size))).a < 0.01, "Barefoot outfits must not paint shoes, soles or the rear head seam")
	var looks := {}
	var icons := {}
	for id in ["japanese_suit","japanese_shirt"]:
		for palette in data.variant_sets[id].palettes:
			var side := Catalog.styled(id,palette.id,"side")
			var center := Catalog.styled(id,palette.id,"center")
			assert(side.hair != center.hair and side.shirt == center.shirt)
			assert(side.part_materials == center.part_materials)
			for styled in [side,center]:
				assert(styled.hud_portrait.get_size()==Vector2(96,192))
				icons[styled.hud_portrait] = true
	assert(icons.size()==10)
	for slot in 6:
		var rider := Catalog.for_slot("japan_subway",slot) as Catalog.Base15
		assert(rider != null and icons.has(rider.hud_portrait))
		looks[[rider.shirt,rider.variant_id,rider.hair]] = true
	assert(looks.size()==6)
	var turbans := {}
	for id in ["british_turban","british_black_turban","british_grey_turban"]:
		var source := Catalog.variant(id,"original",true) as Catalog.Base15
		for palette in data.variant_sets[id].palettes:
			var look := Catalog.variant(id,palette.id,true) as Catalog.Base15
			assert(look.shirt == source.shirt and look.hair == source.hair and look.skin_texture == source.skin_texture)
			turbans[look] = true
			for label in palette.get("bare_parts",[]):
				assert(look.part_materials[label].get_shader_parameter("bare_gain") == look.skin_gain and look.skin_gain != Vector3.ONE)
	assert(turbans.size()==9)
	var openers := {}
	for draw_seed in 128:
		for count in range(2,7):
			var fighters := Catalog.varied_roster("knife_step",count,draw_seed)
			assert(fighters == Catalog.varied_roster("knife_step",count,draw_seed))
			openers[fighters[0]] = true
			var worn := {}
			var models := {}
			for i in count:
				assert(turbans.has(fighters[i]))
				worn[fighters[i]] = true
				models[fighters[i].shirt] = true
				assert(worn.size()==i+1 and models.size()==mini(i+1,3))
	assert(openers.size()==9)
	var starters := {}
	for draw_seed in 128:
		var five_colours := {}
		for item in Catalog.paired_roster("japan_subway",5,draw_seed):
			five_colours[[item.shirt,item.variant_id]] = true
		assert(five_colours.size()==5)
		var roster := Catalog.paired_roster("japan_subway",6,draw_seed)
		assert(roster == Catalog.paired_roster("japan_subway",6,draw_seed))
		starters[roster[0]] = true
		var pairs := {}
		var distinct := {}
		for i in 6:
			var look := roster[i] as Catalog.Base15
			pairs[[look.shirt,look.hair]] = true
			distinct[[look.shirt,look.variant_id,look.hair]] = true
			assert(pairs.size()==mini(i+1,4))
			assert(distinct.size()==i+1)
			if i%2 == 1:
				assert(look.shirt != roster[i-1].shirt and look.hair != roster[i-1].hair)
	assert(starters.size()==10)
	assert(Catalog.data().games.street_crossing.nationality == "VN")
	assert(Catalog.for_slot("street_crossing", 0) == Catalog.appearance("vietnamese_worker"))
	assert(Catalog.for_slot("street_crossing", 1) == Catalog.appearance("vietnamese_commuter"))
	for game in data.games:
		for slot in 6:
			var selected := Catalog.for_slot(game, slot)
			assert(selected == Catalog.for_slot(game, slot), "Replay selection must be stable")
		for role in data.games[game].npcs:
			assert(Catalog.for_slot(game, 0, role) != null)
	# Consumers cannot mutate the cached catalog through the returned dictionary.
	data.games.clear()
	assert(not Catalog.data().games.is_empty())
	print("TEST_RESULT: PASS")
	quit()
