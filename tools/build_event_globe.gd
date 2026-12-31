extends SceneTree
## Rebuilds assets/environment/event_globe. Run with
## --headless --script tools/build_event_globe.gd -- <ne_50m_admin_0_countries.geojson>
## The source file is described in assets/environment/event_globe/SOURCE.txt.
const OUT := "res://assets/environment/event_globe/"
const FLAGS := "res://assets/kenney_flag-pack/Vector/"
const EVENTS := ["JPN", "IND", "AUS", "VNM", "GBR"]
const FLAG_CODES := ["JP", "IN", "AU", "VN", "GB"]
const FLAG_SIZE := 192
const FLAG_PAD := 16

const WIDTH := 2048
const HEIGHT := 1024
const MASK_WIDTH := 1024
const MASK_HEIGHT := 512
# Angular sizes, in degrees on the sphere.
const BORDER := 0.21
const COAST := 0.31
const SHALLOWS := 1.5
const MASK_RANGE := 2.5
const MIN_AREA := 0.8
const SMOOTHING := 4

const OCEAN := Color("0f86c4")
const SHALLOW := Color("38b4d8")
const LINE := Color("fff5e6")
const ICE := Color("e6ecee")
const PALETTE := ["f0604f", "f79a3e", "7cbc55", "12a08f", "a673c4", "e87f9c"]

const CREAM := Color("fff5e6")
const INK := Color("192c46")
const CORAL := Color("ff6554")
const TEAL := Color("16877f")
const YELLOW := Color("ffd35a")

var points := PackedVector2Array()
var lookup := {}
var polygons := []
var edges := {}
var codes: Array[String] = [""]

func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.is_empty():
		push_error("Pass the Natural Earth GeoJSON path after --")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(OUT)
	read_countries(arguments[0])
	smooth_outlines()
	bake_map()
	bake_flags()
	save(stand(), "stand")
	save(pin(), "pin")
	quit()

func save(resource: Resource, id: String) -> void:
	var err := ResourceSaver.save(resource, OUT+id+".res", ResourceSaver.FLAG_COMPRESS)
	assert(err == OK)
	print("saved ", id)

# Neighbours share vertices, so moving a vertex keeps both outlines together.
func vertex(lon: float, lat: float) -> int:
	var key := Vector2i(roundi(lon*10000), roundi(lat*10000))
	if not lookup.has(key):
		lookup[key] = points.size()
		points.append(Vector2(lon, lat))
	return lookup[key]

func edge_key(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))

func area(ring: PackedInt32Array) -> float:
	var sum := 0.0
	var lat := 0.0
	for i in ring.size():
		var a := points[ring[i]]
		var b := points[ring[(i+1)%ring.size()]]
		sum += a.cross(b)
		lat += a.y
	return absf(sum)*0.5*cos(deg_to_rad(lat/ring.size()))

func read_countries(path: String) -> void:
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var raw := []
	var owners := {}
	for feature in source.features:
		codes.append(feature.properties.ADM0_A3)
		var id := codes.size()-1
		var parts: Array = feature.geometry.coordinates
		if feature.geometry.type == "Polygon":
			parts = [parts]
		for part in parts:
			var rings := []
			for loop in part:
				var ring := PackedInt32Array()
				for at in loop:
					var v := vertex(at[0], at[1])
					if ring.is_empty() or ring[-1] != v:
						ring.append(v)
				if ring.size() > 1 and ring[0] == ring[-1]:
					ring.remove_at(ring.size()-1)
				if ring.size() > 2:
					rings.append(ring)
			if rings.is_empty():
				continue
			raw.append({"id": id, "rings": rings, "area": area(rings[0])})
			for ring: PackedInt32Array in rings:
				for i in ring.size():
					var key := edge_key(ring[i], ring[(i+1)%ring.size()])
					if not owners.has(key):
						owners[key] = []
					owners[key].append(raw.size()-1)
	# Slivers too small to draw join the neighbour they touch most; islets go.
	var order := range(raw.size())
	order.sort_custom(func(a, b): return raw[a].area < raw[b].area)
	for index: int in order:
		var item: Dictionary = raw[index]
		if item.area >= MIN_AREA and codes[item.id] != "KAS":
			continue
		var touching := {}
		for ring: PackedInt32Array in item.rings:
			for i in ring.size():
				for other: int in owners[edge_key(ring[i], ring[(i+1)%ring.size()])]:
					if other != index:
						touching[raw[other].id] = touching.get(raw[other].id, 0)+1
		var best := 0
		for id in touching:
			if best == 0 or touching[id] > touching[best]:
				best = id
		if codes[item.id] == "KAS":
			best = codes.find("IND")
		item.id = best
	for item in raw:
		if item.id == 0:
			continue
		polygons.append(item)
		for ring: PackedInt32Array in item.rings:
			for i in ring.size():
				var key := edge_key(ring[i], ring[(i+1)%ring.size()])
				if not edges.has(key):
					edges[key] = []
				edges[key].append(item.id)
	print(polygons.size(), " polygons, ", edges.size(), " edges")

func on_cut(at: Vector2) -> bool:
	return absf(at.x) > 179.99 or at.y < -89.9

func smooth_outlines() -> void:
	var around := {}
	for key: Vector2i in edges:
		for pair in [[key.x, key.y], [key.y, key.x]]:
			if not around.has(pair[0]):
				around[pair[0]] = PackedInt32Array()
			around[pair[0]].append(pair[1])
	for pass_index in SMOOTHING:
		var moved := points.duplicate()
		for v: int in around:
			var near: PackedInt32Array = around[v]
			if near.size() == 2 and not on_cut(points[v]):
				moved[v] = points[v].lerp((points[near[0]]+points[near[1]])*0.5, 0.6)
		points = moved

func raster(width: int, height: int) -> PackedByteArray:
	var ids := PackedByteArray()
	ids.resize(width*height)
	for item in polygons:
		var crossings := {}
		for ring: PackedInt32Array in item.rings:
			for i in ring.size():
				var a := points[ring[i]]
				var b := points[ring[(i+1)%ring.size()]]
				var ay := (90.0-a.y)/180.0*height-0.5
				var by := (90.0-b.y)/180.0*height-0.5
				var ax := (a.x+180.0)/360.0*width-0.5
				var bx := (b.x+180.0)/360.0*width-0.5
				for y in range(maxi(0, ceili(minf(ay, by))), mini(height, ceili(maxf(ay, by)))):
					if not crossings.has(y):
						crossings[y] = PackedFloat32Array()
					crossings[y].append(lerpf(ax, bx, (y-ay)/(by-ay)))
		for y: int in crossings:
			var row: PackedFloat32Array = crossings[y]
			row.sort()
			for i in range(0, row.size()-1, 2):
				for x in range(maxi(0, ceili(row[i])), mini(width, floori(row[i+1])+1)):
					ids[y*width+x] = item.id
	return ids

# Distances are measured on the sphere, which keeps the line width even at
# every latitude of the equirectangular map.
func stroke(field: PackedFloat32Array, width: int, height: int, a: Vector2, b: Vector2, reach: float) -> void:
	var step := 180.0/height
	var top := maxi(0, floori((90.0-maxf(a.y, b.y)-reach)/step))
	var bottom := mini(height-1, ceili((90.0-minf(a.y, b.y)+reach)/step))
	for y in range(top, bottom+1):
		var lat := 90.0-(y+0.5)*step
		var narrow := maxf(cos(deg_to_rad(lat)), 0.02)
		var ax := a.x*narrow
		var dx := (b.x-a.x)*narrow
		var dy := b.y-a.y
		var py := lat-a.y
		var length := maxf(dx*dx+dy*dy, 1e-12)
		var left := floori((minf(a.x, b.x)-reach/narrow+180.0)/step)
		var right := ceili((maxf(a.x, b.x)+reach/narrow+180.0)/step)
		right = mini(right, left+width-1)
		for x in range(left, right+1):
			var px := ((x+0.5)*step-180.0)*narrow-ax
			var t := clampf((px*dx+py*dy)/length, 0.0, 1.0)
			var ox := px-dx*t
			var oy := py-dy*t
			var d := ox*ox+oy*oy
			var index := y*width+posmod(x, width)
			if d < field[index]:
				field[index] = d

func blank(size: int) -> PackedFloat32Array:
	var field := PackedFloat32Array()
	field.resize(size)
	field.fill(1e6)
	return field

# Countries facing each other across a narrow sea should differ too.
func across_water(ids: PackedByteArray) -> Dictionary:
	const STEP := 4
	const REACH := 7
	var close := {}
	for y in range(0, HEIGHT, STEP):
		for x in range(0, WIDTH, STEP):
			var id := ids[y*WIDTH+x]
			if id == 0:
				continue
			for dy in range(0, REACH+1):
				if y+dy*STEP >= HEIGHT:
					break
				for dx in range(-REACH, REACH+1):
					var other := ids[(y+dy*STEP)*WIDTH+posmod(x+dx*STEP, WIDTH)]
					if other != 0 and other != id:
						for pair in [[id, other], [other, id]]:
							if not close.has(pair[0]):
								close[pair[0]] = {}
							close[pair[0]][pair[1]] = true
	return close

func choose_colors(close: Dictionary) -> PackedColorArray:
	var beside := {}
	for key: Vector2i in edges:
		var pair: Array = edges[key]
		for id: int in pair:
			if not beside.has(id):
				beside[id] = {}
			for other: int in pair:
				if other != id:
					beside[id][other] = true
	var order := beside.keys()
	order.sort_custom(func(a, b):
		return a < b if beside[a].size() == beside[b].size() else beside[a].size() > beside[b].size())
	var chosen := {}
	var used := PackedInt32Array()
	used.resize(PALETTE.size())
	for id: int in order:
		var best := -1
		var lowest := 100000
		for slot in PALETTE.size():
			var cost := used[slot]
			for other in beside[id]:
				if chosen.get(other, -1) == slot:
					cost += 10000
			for other in close.get(id, {}):
				if chosen.get(other, -1) == slot:
					cost += 100
			if cost < lowest:
				lowest = cost
				best = slot
		assert(lowest < 10000)
		chosen[id] = best
		used[best] += 1
	var colors := PackedColorArray()
	colors.resize(codes.size())
	for id: int in chosen:
		colors[id] = Color(PALETTE[chosen[id]])
	colors[codes.find("ATA")] = ICE
	return colors

func bake_map() -> void:
	var ids := raster(WIDTH, HEIGHT)
	var coast := blank(WIDTH*HEIGHT)
	var border := blank(WIDTH*HEIGHT)
	var outline := []
	for i in EVENTS.size():
		outline.append(blank(MASK_WIDTH*MASK_HEIGHT))
	for key: Vector2i in edges:
		var a := points[key.x]
		var b := points[key.y]
		if on_cut(a) and on_cut(b):
			continue
		var pair: Array = edges[key]
		var shared := pair.size() > 1
		if shared and pair[0] == pair[1]:
			continue
		if shared:
			stroke(border, WIDTH, HEIGHT, a, b, 0.6)
		else:
			stroke(coast, WIDTH, HEIGHT, a, b, SHALLOWS+0.2)
		for id: int in pair:
			var event := EVENTS.find(codes[id])
			if event >= 0:
				stroke(outline[event], MASK_WIDTH, MASK_HEIGHT, a, b, MASK_RANGE)
	var colors := choose_colors(across_water(ids))
	var pixels := PackedByteArray()
	pixels.resize(WIDTH*HEIGHT*4)
	var soft := 0.7*180.0/HEIGHT
	for i in WIDTH*HEIGHT:
		var id := ids[i]
		var shore := sqrt(coast[i])
		var tint := colors[id]
		if id == 0:
			tint = SHALLOW.lerp(OCEAN, smoothstep(SHALLOWS*0.55, SHALLOWS, shore))
		var line := maxf(clampf((COAST-shore)/soft+0.5, 0.0, 1.0), clampf((BORDER-sqrt(border[i]))/soft+0.5, 0.0, 1.0))
		tint = tint.lerp(LINE, line)
		pixels[i*4] = tint.r8
		pixels[i*4+1] = tint.g8
		pixels[i*4+2] = tint.b8
		# Alpha is the relief: a short bevel under the coastline.
		pixels[i*4+3] = roundi(255*smoothstep(-0.55, 0.55, shore if id else -shore))
	var image := Image.create_from_data(WIDTH, HEIGHT, false, Image.FORMAT_RGBA8, pixels)
	image.generate_mipmaps()
	save(ImageTexture.create_from_image(image), "map")

	# Red: signed distance to the outline of the nearest event country.
	# Green: which event it is.
	var small := raster(MASK_WIDTH, MASK_HEIGHT)
	var mask := PackedByteArray()
	mask.resize(MASK_WIDTH*MASK_HEIGHT*2)
	for i in MASK_WIDTH*MASK_HEIGHT:
		var nearest := 0
		var inside := EVENTS.find(codes[small[i]])
		if inside >= 0:
			nearest = inside
		else:
			for event in EVENTS.size():
				if outline[event][i] < outline[nearest][i]:
					nearest = event
		var distance := minf(sqrt(outline[nearest][i]), MASK_RANGE)/MASK_RANGE
		mask[i*2] = roundi(127.5+127.5*(distance if inside >= 0 else -distance))
		mask[i*2+1] = nearest*50
	save(ImageTexture.create_from_image(Image.create_from_data(MASK_WIDTH, MASK_HEIGHT, false, Image.FORMAT_RG8, mask)), "mask")

func bake_flags() -> void:
	var cell := FLAG_SIZE+FLAG_PAD*2
	var atlas := Image.create_empty(cell*FLAG_CODES.size(), cell, false, Image.FORMAT_RGBA8)
	for i in FLAG_CODES.size():
		var flag := Image.new()
		var err := flag.load_svg_from_string(FileAccess.get_file_as_string(FLAGS+FLAG_CODES[i]+".svg"), FLAG_SIZE/64.0)
		assert(err == OK)
		# The edge is repeated around each flag so mipmaps never mix neighbours.
		for y in cell:
			for x in cell:
				var color := flag.get_pixel(clampi(x-FLAG_PAD, 1, FLAG_SIZE-2), clampi(y-FLAG_PAD, 1, FLAG_SIZE-2))
				atlas.set_pixel(i*cell+x, y, Color(color, 1.0))
	atlas.generate_mipmaps()
	save(ImageTexture.create_from_image(atlas), "flags")

func quad(tool: SurfaceTool, corners: Array, normals: Array, uvs := []) -> void:
	for i in [0, 1, 2, 0, 2, 3]:
		tool.set_normal(normals[i])
		if not uvs.is_empty():
			tool.set_uv(uvs[i])
		tool.add_vertex(corners[i])

# Revolves a closed or open (radius, height) profile around the Y axis.
func lathe(tool: SurfaceTool, profile: PackedVector2Array, sides: int, turn: Transform3D, tint: Callable, smooth := false) -> void:
	for p in profile.size()-1:
		var a := profile[p]
		var b := profile[p+1]
		var flat := Vector2(b.y-a.y, a.x-b.x).normalized()
		var first := flat
		var last := flat
		if smooth:
			if p > 0:
				first = (flat+Vector2(a.y-profile[p-1].y, profile[p-1].x-a.x).normalized()).normalized()
			if p < profile.size()-2:
				last = (flat+Vector2(profile[p+2].y-b.y, b.x-profile[p+2].x).normalized()).normalized()
		for s in sides:
			var u := Vector2.from_angle(TAU*s/sides)
			var v := Vector2.from_angle(TAU*(s+1)/sides)
			var place := func(at: Vector2, around: Vector2) -> Vector3:
				return Vector3(at.x*around.x, at.y, at.x*around.y)
			tool.set_color(tint.call(s, p))
			var corners := [turn*place.call(a, v), turn*place.call(b, v), turn*place.call(b, u), turn*place.call(a, u)]
			var normals := [turn.basis*place.call(first, v), turn.basis*place.call(last, v), turn.basis*place.call(last, u), turn.basis*place.call(first, u)]
			quad(tool, corners, normals)

# A drum with rounded rims, listed from bottom to top.
func drum(radius: float, bottom: float, top: float, bevel: float) -> PackedVector2Array:
	var profile := PackedVector2Array([Vector2(0, bottom)])
	for k in 4:
		var angle := k*PI/6
		profile.append(Vector2(radius-bevel+bevel*sin(angle), bottom+bevel-bevel*cos(angle)))
	for k in 4:
		var angle := k*PI/6
		profile.append(Vector2(radius-bevel+bevel*cos(angle), top-bevel+bevel*sin(angle)))
	profile.append(Vector2(0, top))
	return profile

func ball(radius: float, rings: int) -> PackedVector2Array:
	var profile := PackedVector2Array()
	for k in rings+1:
		profile.append(Vector2(sin(PI*k/rings), -cos(PI*k/rings))*radius)
	return profile

func stand() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The ring stands in the XY plane; the globe tilts on its two side pivots.
	var facing := Transform3D(Basis(Vector3.RIGHT, PI/2), Vector3.ZERO)
	var band := PackedVector2Array()
	for k in 13:
		var angle := -TAU*k/12.0+PI
		var round_side := Vector2(cos(angle), -sin(angle))
		band.append(Vector2(1.125, 0)+Vector2(signf(round_side.x)*pow(absf(round_side.x), 0.6)*0.047, signf(round_side.y)*pow(absf(round_side.y), 0.6)*0.085))
	var stripes := [CORAL, CREAM, YELLOW, CREAM, TEAL, CREAM]
	lathe(tool, band, 96, facing, func(s: int, _p: int) -> Color: return stripes[(s/4)%6], true)
	for side in [-1.0, 1.0]:
		var hinge := Transform3D(Basis(Vector3.BACK, -side*PI/2), Vector3.ZERO)
		lathe(tool, drum(0.05, 0.985, 1.09, 0.012), 16, hinge, func(_s: int, _p: int) -> Color: return INK, true)
		lathe(tool, drum(0.06, 1.13, 1.2, 0.01), 16, hinge, func(_s: int, _p: int) -> Color: return INK, true)
		lathe(tool, drum(0.105, 1.18, 1.265, 0.03), 24, hinge, func(_s: int, _p: int) -> Color: return YELLOW, true)
	var upright := Transform3D.IDENTITY
	lathe(tool, drum(0.19, -1.25, -1.115, 0.035), 28, upright, func(_s: int, _p: int) -> Color: return YELLOW, true)
	lathe(tool, drum(0.40, -1.31, -1.21, 0.04), 48, upright, func(_s: int, _p: int) -> Color: return CREAM, true)
	lathe(tool, drum(0.56, -1.42, -1.29, 0.05), 48, upright, func(_s: int, _p: int) -> Color: return CORAL, true)
	tool.index()
	return tool.commit()

func ripple(x: float) -> float:
	return 0.022*sin(x*15.0)

func column(x: float, x0: float, x1: float, radius: float) -> float:
	var inset := maxf(0.0, radius-minf(x-x0, x1-x))
	return radius-sqrt(maxf(0.0, radius*radius-inset*inset))

# A softly waving cloth panel with rounded corners.
func cloth(tool: SurfaceTool, area_rect: Rect2, radius: float, front: float, color: Color, depth: float) -> void:
	var x0 := area_rect.position.x
	var x1 := area_rect.end.x
	var stops := PackedFloat32Array()
	for k in 4:
		stops.append(x0+radius*(1.0-cos(k*PI/6)))
	for k in range(1, 8):
		stops.append(lerpf(x0+radius, x1-radius, k/8.0))
	for k in range(3, -1, -1):
		stops.append(x1-radius*(1.0-cos(k*PI/6)))
	tool.set_color(color)
	for i in stops.size()-1:
		var spots := []
		for x in [stops[i], stops[i+1]]:
			var cut := column(x, x0, x1, radius)
			var normal := Vector3(-0.022*15.0*cos(x*15.0), 0, 1).normalized()
			spots.append([Vector3(x, area_rect.position.y+cut, ripple(x)+front), Vector3(x, area_rect.end.y-cut, ripple(x)+front), normal])
		var a: Array = spots[0]
		var b: Array = spots[1]
		var uvs := []
		for at: Vector3 in [a[0], a[1], b[1], b[0]]:
			uvs.append(Vector2((at.x-x0)/area_rect.size.x, 1.0-(at.y-area_rect.position.y)/area_rect.size.y))
		quad(tool, [a[0], a[1], b[1], b[0]], [a[2], a[2], b[2], b[2]], uvs)
		if depth > 0.0:
			var back := Vector3(0, 0, -depth)
			quad(tool, [a[1], a[1]+back, b[1]+back, b[1]], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], uvs)
			quad(tool, [a[0]+back, a[0], b[0], b[0]+back], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN], uvs)

# The tip is the origin. Vertex alpha 0 marks the face that shows the flag.
func pin() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_uv(Vector2.ZERO)
	var pole := PackedVector2Array([Vector2(0, -0.01), Vector2(0.009, 0.12), Vector2(0.018, 0.27), Vector2(0.018, 0.74)])
	lathe(tool, pole, 10, Transform3D.IDENTITY, func(_s: int, _p: int) -> Color: return INK, true)
	lathe(tool, ball(0.052, 8), 14, Transform3D(Basis.IDENTITY, Vector3(0, 0.76, 0)), func(_s: int, _p: int) -> Color: return CORAL, true)
	cloth(tool, Rect2(0.0, 0.29, 0.44, 0.42), 0.035, 0.012, CREAM, 0.03)
	cloth(tool, Rect2(0.032, 0.31, 0.38, 0.38), 0.02, 0.017, Color(1, 1, 1, 0), 0.0)
	tool.index()
	return tool.commit()
