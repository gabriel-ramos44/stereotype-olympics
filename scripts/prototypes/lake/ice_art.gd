extends Node3D
## How the plates look. One mesh for the whole island and one texel for the state of each plate. Decides nothing.
const Scenery = preload("res://scripts/prototypes/lake/scenery.gd")
const ICE = preload("res://scripts/prototypes/lake/lake_ice.gdshader")
const SLUSH = preload("res://scripts/prototypes/lake/lake_slush.gdshader")
## Points added on each side of a plate, to chip the rim.
const CHIPS := 3
const GAP := 0.03
const BEVEL := 0.09
const SLUSH_WIDTH := 0.34
const STEPS := 3
const FLOATS := 4

## A plate changed: 0 firm, 1 wet, 2 loose, 3 melted, 4 sunk with its piece.
signal turned(at: Vector2, look: int)

var ice: Node3D
var looks := PackedFloat32Array()
var map: ImageTexture
var material := ShaderMaterial.new()
var slush := ShaderMaterial.new()
var clock := 0.0
var dirty := false
## The round is over, so the path of the bear no longer matters.
var unmarked := false
## The island of the round before stays in sight until this one is ready.
var previous: Node3D
var thick := 0.0
var centers := PackedVector2Array()
var shapes: Array[PackedVector2Array] = []
var layers: Array[Layer] = []
var task := -1

func setup(source: Node3D) -> void:
	ice = source
	looks.resize(ice.plates.size() * FLOATS)
	map = ImageTexture.create_from_image(state_image())
	material.shader = ICE
	slush.shader = SLUSH
	slush.render_priority = 1
	for item: ShaderMaterial in [material, slush]:
		item.set_shader_parameter("plates_map", map)
		item.set_shader_parameter("noise_map", Scenery.noise())
	thick = ice.THICK
	for plate in ice.plates:
		centers.append(plate.center)
		shapes.append(plate.shape)
	task = WorkerThreadPool.add_task(build)

## Without a round before, the island has to be there at once.
func replace(old: Node3D) -> void:
	previous = old
	if old == null:
		finish()
	else:
		old.art.finish()

func finish() -> void:
	if task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(task)
	task = -1
	show_layer(layers[0], material)
	show_layer(layers[1], slush).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers.clear()
	if is_instance_valid(previous):
		previous.queue_free()

func _exit_tree() -> void:
	if task >= 0:
		WorkerThreadPool.wait_for_task_completion(task)
		task = -1

func state_image() -> Image:
	return Image.create_from_data(ice.plates.size(), 1, false, Image.FORMAT_RGBAF, looks.to_byte_array())

func build() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var body := Layer.new()
	var ring := Layer.new()
	for number in centers.size():
		var middle := centers[number]
		var shape := shapes[number]
		var tag := PackedFloat32Array([middle.x, middle.y, number, 0.0])
		var outline := PackedVector2Array()
		for i in 6:
			var from := shape[i] - middle
			var to := shape[(i + 1) % 6] - middle
			for j in CHIPS + 1:
				outline.append(from.lerp(to, (j + (rng.randf_range(-0.2, 0.2) if j else 0.0)) / (CHIPS + 1)))
		var count := outline.size()
		var first := body.points.size()
		body.add(raised(middle, 0.0), Vector3.UP, Vector2(1, 0), tag)
		for i in count:
			var corner := outline[i]
			var reach := corner.length()
			var out := Vector3(corner.x, 0, corner.y) / reach
			var chip := GAP + rng.randf() * rng.randf() * 0.07
			var bevel := chip + BEVEL * rng.randf_range(0.6, 1.4)
			var rim := middle + corner * (1.0 - chip / reach)
			body.add(raised(middle + corner * (1.0 - bevel / reach), 0.0), (Vector3.UP + out * 0.12).normalized(), Vector2(bevel / reach, 0), tag)
			body.add(raised(rim, -0.045), (Vector3.UP + out * 0.75).normalized(), Vector2(0, 0), tag)
			body.add(raised(rim, -0.045), out, Vector2(0, 0), tag)
			body.add(raised(middle + corner * (1.0 - (chip + 0.05) / reach), -thick), out, Vector2(0, 1), tag)
			var a := first + 1 + i * 4
			var b := first + 1 + (i + 1) % count * 4
			body.index.append_array([first, a, b, a, a + 1, b + 1, a, b + 1, b, a + 2, a + 3, b + 3, a + 2, b + 3, b + 2])
		first = ring.points.size()
		for i in count:
			var corner := outline[i]
			var reach := corner.length()
			ring.add(raised(middle + corner * (1.0 - 0.14 / reach), Scenery.WATER + 0.015), Vector3.UP, Vector2(0, 0), tag)
			ring.add(raised(middle + corner * (1.0 + SLUSH_WIDTH / reach), Scenery.WATER + 0.015), Vector3.UP, Vector2(1, 0), tag)
			var a := first + i * 2
			var b := first + (i + 1) % count * 2
			ring.index.append_array([a, a + 1, b + 1, a, b + 1, b])
	layers = [body, ring]

static func raised(at: Vector2, height: float) -> Vector3:
	return Vector3(at.x, height, at.y)

class Layer:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var places := PackedVector2Array()
	var tags := PackedFloat32Array()
	var index := PackedInt32Array()

	func add(at: Vector3, normal: Vector3, place: Vector2, tag: PackedFloat32Array) -> void:
		points.append(at)
		normals.append(normal)
		places.append(place)
		tags.append_array(tag)

func show_layer(layer: Layer, look: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = layer.points
	arrays[Mesh.ARRAY_NORMAL] = layer.normals
	arrays[Mesh.ARRAY_TEX_UV] = layer.places
	arrays[Mesh.ARRAY_CUSTOM0] = layer.tags
	arrays[Mesh.ARRAY_INDEX] = layer.index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = look
	add_child(item)
	return item

func refresh(plate: Object) -> void:
	var look: int = plate.state
	if plate.state == ice.HOLE and plate.cut:
		look = 4
	var at: int = plate.index * FLOATS
	var part := clampi(int((1.0 - plate.left / ice.melt_time) * STEPS), 0, STEPS - 1) if plate.state == ice.WET else 0
	var marked := int(not unmarked and ice.marked.has(plate.index))
	var before := int(looks[at])
	# Sending the map to the graphics card stalls it, so only what changes the picture counts.
	if look == before and part == int(looks[at + 1]) and marked == int(looks[at + 3]):
		return
	looks[at] = look
	looks[at + 1] = part
	looks[at + 3] = marked
	dirty = true
	if look != before:
		looks[at + 2] = clock
		turned.emit(plate.center, look)

## Only the picture changes: the rules keep their list.
func unmark() -> void:
	unmarked = true
	for plate in ice.plates:
		refresh(plate)

func point_to(way: Vector2) -> void:
	material.set_shader_parameter("way", way)

func _process(delta: float) -> void:
	clock += delta
	material.set_shader_parameter("clock", clock)
	slush.set_shader_parameter("clock", clock)
	if task >= 0 and WorkerThreadPool.is_task_completed(task):
		finish()
	if dirty:
		dirty = false
		map.update(state_image())
