extends SceneTree
## Builds the meshes, the bear and the shore maps of the frozen lake. Run with --headless --script tools/build_lake_art.gd
## Add "-- quick" to skip the shore.
const Forge = preload("res://tools/build_factory_forge.gd")
const Props = preload("res://tools/build_lake_props.gd")
const Bear = preload("res://tools/build_lake_bear.gd")
const Scenery = preload("res://scripts/prototypes/lake/scenery.gd")
const Arena = preload("res://scripts/prototypes/lake/arena.gd")
const OUT := Scenery.MODELS
const TEXELS := 11.0
const CELL := 0.3

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	store_texture("noise", noise())
	var bottle := Props.bottle()
	bottle.shade(0.25, 0.4, 20, false)
	store("bottle", bottle)
	assert(ResourceSaver.save(Bear.build(), OUT + "bear.scn", ResourceSaver.FLAG_COMPRESS) == OK)
	var props := Props.all()
	for key: String in props:
		props[key].shade(0.5, 0.9)
		store(key, props[key])
	if not "quick" in OS.get_cmdline_user_args():
		for count: int in Arena.RADII:
			shore(count, Arena.RADII[count], props)
	quit()

func save(key: String, resource: Resource) -> void:
	assert(ResourceSaver.save(resource, OUT + key + ".res", ResourceSaver.FLAG_COMPRESS) == OK)

func store(key: String, it: Forge) -> void:
	var mesh := it.commit()
	save(key, mesh)
	print("BUILT ", key, " triangles ", it.index.size() / 3, " size ", mesh.get_aabb().size.snappedf(0.01))

func store_texture(key: String, image: Image) -> void:
	image.generate_mipmaps()
	save(key, ImageTexture.create_from_image(image))

## Red: soft clouds. Green: distance to the closest crack. Blue: fine grain.
func noise() -> Image:
	var size := 256
	var clouds := FastNoiseLite.new()
	clouds.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	clouds.frequency = 0.02
	clouds.fractal_octaves = 4
	var cracks := FastNoiseLite.new()
	cracks.noise_type = FastNoiseLite.TYPE_CELLULAR
	cracks.frequency = 0.03
	cracks.cellular_jitter = 1.0
	cracks.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	cracks.fractal_type = FastNoiseLite.FRACTAL_NONE
	cracks.domain_warp_enabled = true
	cracks.domain_warp_amplitude = 6.0
	cracks.domain_warp_frequency = 0.05
	var grain := FastNoiseLite.new()
	grain.frequency = 0.11
	grain.fractal_octaves = 3
	var layers := [clouds.get_seamless_image(size, size, false, false, 0.2), cracks.get_seamless_image(size, size, false, false, 0.12), grain.get_seamless_image(size, size, false, false, 0.2)]
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			image.set_pixel(x, y, Color(layers[0].get_pixel(x, y).r, layers[1].get_pixel(x, y).r, layers[2].get_pixel(x, y).r))
	return image

func shore(count: int, radius: float, props: Dictionary) -> void:
	var all := Forge.new()
	var poses := Scenery.plan(radius)
	for key: String in poses:
		for pose: Transform3D in poses[key]:
			all.append(props[key], pose)
	# The land is a grid, without what lies deep under the lake.
	var steps := Vector2i((Scenery.SPAN / CELL).floor())
	var seen := Scenery.view(radius) + Vector2.ONE * 1.3
	var numbers := {}
	var points := PackedVector3Array()
	var index := PackedInt32Array()
	for y in steps.y:
		for x in steps.x:
			var middle := (Vector2(x, y) - Vector2(steps) * 0.5) * CELL
			if absf(middle.x) > seen.x or absf(middle.y) > seen.y:
				continue
			var corners := []
			var highest := -INF
			for step: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				corners.append(Vector2i(x, y) + step)
				highest = maxf(highest, Scenery.inland((Vector2(corners[-1]) - Vector2(steps) * 0.5) * CELL, radius))
			# The water there hides it completely.
			if highest < -0.1:
				continue
			for corner: Vector2i in corners:
				if not numbers.has(corner):
					var at := (Vector2(corner) - Vector2(steps) * 0.5) * CELL
					numbers[corner] = points.size()
					points.append(Vector3(at.x, Scenery.height(at, radius), at.y))
			index.append_array([numbers[corners[0]], numbers[corners[1]], numbers[corners[2]], numbers[corners[0]], numbers[corners[2]], numbers[corners[3]]])
	var normals := PackedVector3Array()
	for point in points:
		var at := Vector2(point.x, point.z)
		normals.append(Vector3(Scenery.height(at - Vector2(0.1, 0), radius) - Scenery.height(at + Vector2(0.1, 0), radius), 0.2, Scenery.height(at - Vector2(0, 0.1), radius) - Scenery.height(at + Vector2(0, 0.1), radius)).normalized())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	save("shore_%d" % count, mesh)
	# Red: shade of the props. Green: metres inland, from -2 to 6. Blue: smooth ice.
	var solid := all.blockers(false)
	var rays := Forge.dome(18)
	var size := Vector2i(Scenery.SPAN * TEXELS)
	var half := Scenery.view(radius) + Vector2.ONE * 0.5
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	for y in size.y:
		for x in size.x:
			var at := (Vector2(x + 0.5, y + 0.5) / Vector2(size) - Vector2(0.5, 0.5)) * Scenery.SPAN
			var away := Scenery.inland(at, radius)
			var open := 1.0
			if away > -0.3 and absf(at.x) < half.x and absf(at.y) < half.y:
				open = Forge.openness(solid, Vector3(at.x, Scenery.height(at, radius) + 0.05, at.y), Vector3.UP, rays, 1.2)
			image.set_pixel(x, y, Color(open, clampf((away + 2.0) / 8.0, 0.0, 1.0), Scenery.shelf(at, radius)))
	store_texture("ground_%d" % count, image)
	print("BUILT shore ", count, " scenery triangles ", all.index.size() / 3)
