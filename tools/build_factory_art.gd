extends SceneTree
## Builds the meshes and floor maps of the counterfeit factory. Run with --headless --script tools/build_factory_art.gd
## Then run tools/build_factory_icons.gd with rendering for the HUD icons. Add "-- quick" to skip the floor maps.
const Forge = preload("res://tools/build_factory_forge.gd")
const Goods = preload("res://tools/build_factory_goods.gd")
const Props = preload("res://tools/build_factory_props.gd")
const Layout = preload("res://scripts/prototypes/factory/layout.gd")
const Hall = preload("res://scripts/prototypes/factory/hall.gd")
const OUT := "res://assets/environment/factory/"
const TEXELS := 12.0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var station := Goods.station()
	var goods := {"box": Goods.box(), "box_spare": Goods.box(true), "gate": Goods.gate(), "ram": Goods.ram(), "junk": Goods.junk(), "deck": Goods.deck(), "hook": Goods.hook(), "helmet": Goods.helmet(), "rail": Goods.rail(), "rail_post": Goods.rail_post()}
	for kind in 5:
		goods["part_%d" % kind] = Goods.product(kind)
	for key: String in goods:
		# Carried and thrown things have no floor below them.
		goods[key].shade(0.22 if key == "junk" else 0.4, 0.5, 20, key in ["gate", "deck", "rail", "rail_post"])
		store(key, goods[key])
	store("lamp", Goods.lamp())
	station.shade(0.5, 0.9)
	store("station", station)
	store_texture("pad_shade", pad_shade(station))
	var props := Props.all()
	for key: String in props:
		props[key].shade(0.5, 0.9)
		store(key, props[key])
	if not "quick" in OS.get_cmdline_user_args():
		var rail := Goods.rail()
		for count in range(2, 7):
			ground(count, station, props, rail)
	quit()

func store(key: String, it: Forge) -> void:
	var mesh := it.commit()
	assert(ResourceSaver.save(mesh, OUT + key + ".res", ResourceSaver.FLAG_COMPRESS) == OK)
	print("BUILT ", key, " triangles ", it.index.size() / 3, " size ", mesh.get_aabb().size.snappedf(0.01))

func store_texture(key: String, image: Image) -> void:
	image.generate_mipmaps()
	assert(ResourceSaver.save(ImageTexture.create_from_image(image), OUT + key + ".res", ResourceSaver.FLAG_COMPRESS) == OK)

func pad_shade(station: Forge) -> Image:
	var size := Vector2i(144, 128)
	var image := Image.create(size.x, size.y, false, Image.FORMAT_R8)
	var solid := station.blockers(false)
	var rays := Forge.dome(40)
	for y in size.y:
		for x in size.x:
			var at := Vector3(((x + 0.5) / size.x - 0.5) * Layout.WIDTH, 0.045, ((y + 0.5) / size.y - 0.5) * Layout.DEPTH)
			image.set_pixel(x, y, Color(Forge.openness(solid, at, Vector3.UP, rays, 0.9), 0, 0))
	return image

## Red is the shade that props, stations and rails leave on the floor. Green is the light of the lamps.
func ground(count: int, station: Forge, props: Dictionary, rail: Forge) -> void:
	var all := Forge.new()
	var poses := Hall.plan(count)
	for key: String in poses:
		for pose: Transform3D in poses[key]:
			all.append(props[key], pose)
	var radius: float = Layout.RADII[count]
	for slot in count:
		all.append(station, Layout.station(slot, count, radius))
	for piece in Layout.rail_pieces(count, radius):
		all.append(rail, Transform3D(Basis.looking_at(piece[1] - piece[0]) * Basis.from_scale(Vector3(1, 1, piece[0].distance_to(piece[1]))), (piece[0] + piece[1]) * 0.5))
	var solid := all.blockers(false)
	var size := Vector2i(Hall.SPAN * TEXELS)
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RG8)
	var rays := Forge.dome(18)
	var pools := Hall.pools(count)
	for y in size.y:
		for x in size.x:
			var at := Vector3(((x + 0.5) / size.x - 0.5) * Hall.SPAN.x, 0.05, ((y + 0.5) / size.y - 0.5) * Hall.SPAN.y)
			var open := 1.0
			# The middle of the play floor has nothing near it.
			if Vector2(at.x, at.z).length() > Layout.rail_at(radius) - 1.1:
				open = Forge.openness(solid, at, Vector3.UP, rays, 1.3)
			var warm := 0.0
			for pool: Array in pools:
				var near := clampf(1.0 - Vector2(at.x - pool[0], at.z - pool[1]).length() / pool[2], 0.0, 1.0)
				warm += pool[3] * near * near * (3.0 - 2.0 * near)
			image.set_pixel(x, y, Color(open, minf(1.0, warm), 0))
	store_texture("ground_%d" % count, image)
	print("BUILT ground ", count, " scenery triangles ", all.index.size() / 3, " pieces ", poses.size())
