extends RefCounted
## Opt in once after binding the base body. Keep the existing expression material
## per actor, and share all baked resources between instances.
const Appearance = preload("res://scripts/characters/character_appearance.gd")
const PORTRAIT = preload("res://scripts/ui/stadium_portrait.gdshader")

enum Lighting { OUTDOOR, INDOOR }
static var indoor_materials: Dictionary[ShaderMaterial, ShaderMaterial] = {}

static func configure_part(part: MeshInstance3D, lighting: Lighting) -> void:
	if lighting == Lighting.OUTDOOR:
		return
	var source := part.mesh.surface_get_material(0) as ShaderMaterial
	if not indoor_materials.has(source):
		var indoor := source.duplicate() as ShaderMaterial
		indoor.set_shader_parameter("indoor", true)
		indoor_materials[source] = indoor
	part.material_override = indoor_materials[source]

static func apply(visual: Node3D, skeleton: Skeleton3D, material: ShaderMaterial, appearance: Appearance, lighting: Lighting = Lighting.OUTDOOR) -> void:
	material.shader = PORTRAIT
	material.set_shader_parameter("indoor", lighting == Lighting.INDOOR)
	material.set_shader_parameter("fabric_sheen", appearance.portrait_fabric_sheen)
	material.set_shader_parameter("fabric_tint", appearance.portrait_fabric_tint)
	material.set_shader_parameter("variant_fabric", appearance.variant_fabric)
	material.set_shader_parameter("variant_flower", appearance.variant_flower)
	material.set_shader_parameter("variant_shorts", appearance.variant_shorts)
	material.set_shader_parameter("gold_trim", appearance.portrait_gold_trim)
	material.set_shader_parameter("garment_cut", appearance.portrait_cut)
	if appearance.portrait_outfit_detail:
		material.set_shader_parameter("use_detail", true)
		material.set_shader_parameter("outfit_detail", appearance.portrait_outfit_detail)
	for body in visual.find_children("*", "MeshInstance3D", true, false):
		if body.material_override == material:
			if appearance.portrait_outfit_mesh:
				body.mesh = appearance.portrait_outfit_mesh
			if appearance.portrait_footwear:
				var shoes := MeshInstance3D.new()
				shoes.name = "Footwear"
				shoes.mesh = appearance.portrait_footwear
				configure_part(shoes, lighting)
				shoes.skin = body.skin
				shoes.skeleton = body.skeleton
				shoes.transform = body.transform
				body.get_parent().add_child(shoes)
	if appearance.portrait_hair:
		var mount := BoneAttachment3D.new()
		skeleton.add_child(mount)
		mount.bone_name = "Head"
		var hair := MeshInstance3D.new()
		hair.mesh = appearance.portrait_hair
		configure_part(hair, lighting)
		if appearance.variant_hair:
			hair.material_override = appearance.variant_hair
		mount.add_child(hair)
