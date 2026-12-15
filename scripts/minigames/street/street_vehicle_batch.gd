extends RefCounted
## Build immutable opaque body meshes once per model, leaving moving/glass parts intact.
static var enabled := true
static var cache := {}

static func apply(model: Node3D, key: String) -> void:
	if not enabled:
		return
	if not cache.has(key):
		var groups := {}
		collect(model, model, Transform3D.IDENTITY, groups, true)
		var batches := []
		for group in groups.values():
			if group.parts.size() < 2:
				continue
			var surface := SurfaceTool.new()
			surface.begin(Mesh.PRIMITIVE_TRIANGLES)
			for part in group.parts:
				surface.append_from(part.mesh, 0, part.transform)
			surface.set_material(group.material)
			batches.append({"mesh": surface.commit(), "paths": group.paths, "shadow": group.shadow, "layers": group.layers})
		cache[key] = batches
	for batch in cache[key]:
		for path in batch.paths:
			# Retain marker/parent transforms, especially parents of animated wheels.
			var source: MeshInstance3D = model.get_node(path)
			source.mesh = null
		var body := MeshInstance3D.new()
		body.name = "BatchedBody"
		body.mesh = batch.mesh
		body.cast_shadow = batch.shadow
		body.layers = batch.layers
		model.add_child(body)

static func collect(root: Node3D, node: Node3D, parent: Transform3D, groups: Dictionary, inherited_visible: bool) -> void:
	var transform := parent * node.transform
	var label := String(node.name).to_lower()
	if "wheel" in label or "steer" in label:
		return
	var visible := inherited_visible and node.visible
	if visible and node is MeshInstance3D and node.mesh != null and node.mesh.get_surface_count() == 1 and node.skin == null:
		var material: Material = node.get_active_material(0)
		# Transparent parts keep their original bounds/order and exact original material.
		if material is BaseMaterial3D and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			var key := "%s/%s/%s" % [material.get_instance_id(), node.cast_shadow, node.layers]
			if not groups.has(key):
				groups[key] = {"parts": [], "paths": [], "material": material, "shadow": node.cast_shadow, "layers": node.layers}
			groups[key].parts.append({"mesh": node.mesh, "transform": transform})
			groups[key].paths.append(root.get_path_to(node))
	for child in node.get_children():
		if child is Node3D:
			collect(root, child, transform, groups, visible)
