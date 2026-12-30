extends RefCounted
## Authorship-only scatter using the local CC0 Quaternius pack.
const DIRECTORY := "res://assets/Stylized Nature MegaKit[Standard]/glTF/"
const REGION_SIZE := 48.0
var sources: Dictionary = {}
var batches: Dictionary = {}
var templates: Dictionary = {}

func prepare(label: String) -> void:
	if sources.has(label):
		return
	var scene := load(DIRECTORY+label+".gltf") as PackedScene
	assert(scene != null, "The local coastal asset must be imported")
	var model := scene.instantiate()
	var parts: Array[Dictionary] = []
	collect(model,Transform3D.IDENTITY,parts)
	var bounds: AABB = parts[0].transform * parts[0].mesh.get_aabb()
	for part in parts:
		bounds = bounds.merge(part.transform * part.mesh.get_aabb())
	var size := maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))
	var origin := Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	for part in parts:
		part.transform.origin -= origin
		part.transform.origin /= size
		part.transform.basis = part.transform.basis.scaled(Vector3.ONE/size)
	sources[label] = parts
	model.free()

func collect(node: Node3D, parent: Transform3D, parts: Array[Dictionary]) -> void:
	var transform := parent*node.transform
	if node is MeshInstance3D and node.mesh != null:
		parts.append({"mesh":node.mesh,"transform":transform})
	for child in node.get_children():
		if child is Node3D:
			collect(child,transform,parts)

func scatter(label: String, position: Vector3, size: Vector3, yaw: float, finish: Material = null) -> void:
	prepare(label)
	var ratio := size/size.z
	var transform := Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*size.z),position)
	for index in sources[label].size():
		var part: Dictionary = sources[label][index]
		var cell := 26.0 if label.begins_with("TwistedTree") or label.begins_with("Bush") else REGION_SIZE
		var region := Vector2i(floori(position.x/cell),floori(position.z/cell))
		var material_key: int = finish.get_instance_id() if finish != null else 0
		if label.begins_with("Rock_"):
			# Rocks have individually sculpted proportions. Bake them by region
			# to preserve their normals without creating one draw per variant.
			var key := "%s_%d_%s_%d" % [label,index,region,material_key]
			if not batches.has(key):
				batches[key] = {"mesh":part.mesh,"finish":finish,"transforms":[],"baked":true}
			batches[key].transforms.append(Transform3D(Basis(Vector3.UP,yaw)*Basis.from_scale(size),position)*part.transform)
			continue
		# Bake each aspect ratio once using the original normal transformation.
		# Uniform instance scales then preserve the baked scene's lighting.
		var solid: bool = finish is StandardMaterial3D and finish.albedo_texture == null and not finish.normal_enabled and not finish.vertex_color_use_as_albedo
		var template_key := "%s_%d_%.6f_%.6f" % [label,index,ratio.x,ratio.y]
		if solid: template_key += "_solid"
		if not templates.has(template_key):
			var template := ArrayMesh.new()
			for surface_index in part.mesh.get_surface_count():
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				surface.append_from(part.mesh,surface_index,Transform3D(Basis.from_scale(ratio),Vector3.ZERO)*part.transform)
				if solid:
					# Opaque, flat-colour foliage needs positions and normals only.
					var data := surface.commit_to_arrays()
					for attribute in range(Mesh.ARRAY_TANGENT,Mesh.ARRAY_INDEX):
						data[attribute] = null
					template.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
					continue
				var finish_material: Material = part.mesh.surface_get_material(surface_index)
				if label.begins_with("TwistedTree") and finish_material is StandardMaterial3D and finish_material.albedo_texture and "Leaves" in finish_material.albedo_texture.resource_path:
					var leaves := ShaderMaterial.new()
					leaves.shader = preload("res://scenes/minigames/kangaroo/maps/coast/gum_leaves.gdshader")
					leaves.set_shader_parameter("leaf_mask",finish_material.albedo_texture)
					finish_material = leaves
				surface.set_material(finish_material)
				surface.commit(template)
			templates[template_key] = template
		var key := "%s_%s_%d" % [template_key,region,material_key]
		if not batches.has(key):
			batches[key] = {"mesh":templates[template_key],"finish":finish,"transforms":[]}
		batches[key].transforms.append(transform)

func save_to(parent: Node3D) -> void:
	for key in batches:
		var batch: Dictionary = batches[key]
		var source: Mesh = batch.mesh
		if batch.get("baked",false):
			var baked := ArrayMesh.new()
			for surface_index in source.get_surface_count():
				var surface := SurfaceTool.new()
				surface.begin(Mesh.PRIMITIVE_TRIANGLES)
				for transform: Transform3D in batch.transforms:
					surface.append_from(source,surface_index,transform)
				if batch.finish != null:
					var data := surface.commit_to_arrays()
					for attribute in range(Mesh.ARRAY_TANGENT,Mesh.ARRAY_INDEX):
						data[attribute] = null
					baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
					baked.surface_set_material(surface_index,batch.finish)
				else:
					surface.set_material(source.surface_get_material(surface_index))
					surface.commit(baked)
			var node := MeshInstance3D.new()
			node.name = key.validate_node_name()
			node.mesh = baked
			parent.add_child(node)
			continue
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = source
		instances.instance_count = batch.transforms.size()
		var buffer := PackedFloat32Array()
		buffer.resize(instances.instance_count*12)
		var bounds: AABB = batch.transforms[0]*source.get_aabb()
		for index in batch.transforms.size():
			var transform: Transform3D = batch.transforms[index]
			var offset: int = index*12
			for axis in 3:
				buffer[offset+axis*4] = transform.basis.x[axis]
				buffer[offset+axis*4+1] = transform.basis.y[axis]
				buffer[offset+axis*4+2] = transform.basis.z[axis]
				buffer[offset+axis*4+3] = transform.origin[axis]
			bounds = bounds.merge(transform*source.get_aabb())
		# Write the serializable buffer directly, including in a headless build.
		instances.buffer = buffer
		instances.custom_aabb = bounds
		var node := MultiMeshInstance3D.new()
		node.name = key.validate_node_name()
		node.multimesh = instances
		node.material_override = batch.finish
		parent.add_child(node)
