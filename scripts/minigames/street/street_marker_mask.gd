extends Node
## A shared low-resolution silhouette keeps world markers behind the runners.
const MASK_LAYER := 1 << 19
var source: Camera3D
var viewport: SubViewport
var camera: Camera3D

func setup(arena: Node3D, markers: Array[MeshInstance3D]) -> void:
	source = arena.camera
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100
	viewport = SubViewport.new()
	viewport.transparent_bg = true
	viewport.world_3d = arena.get_world_3d()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.positional_shadow_atlas_size = 0
	add_child(viewport)
	camera = Camera3D.new()
	camera.cull_mask = MASK_LAYER
	viewport.add_child(camera)
	camera.current = true
	# Render the existing animated meshes, using their original skeleton and poses.
	for actor in arena.actors:
		for mesh: MeshInstance3D in actor.visual.find_children("*", "MeshInstance3D", true, false):
			mesh.layers |= MASK_LAYER
	for marker in markers:
		var material := ShaderMaterial.new()
		material.shader = preload("res://scripts/minigames/street/street_marker.gdshader")
		material.render_priority = 100
		material.set_shader_parameter("ring_color", marker.mesh.material.albedo_color)
		material.set_shader_parameter("runner_mask", viewport.get_texture())
		marker.material_override = material
	_process(0.0)

func _process(_delta: float) -> void:
	var target := Vector2i(source.get_viewport().get_visible_rect().size * 0.5)
	if viewport.size != target:
		viewport.size = target
	camera.global_transform = source.global_transform
	camera.projection = source.projection
	camera.size = source.size
	camera.fov = source.fov
	camera.near = source.near
	camera.far = source.far
	camera.keep_aspect = source.keep_aspect
