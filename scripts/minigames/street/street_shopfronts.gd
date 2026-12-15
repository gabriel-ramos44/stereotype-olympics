extends Node3D
## Static Vietnamese-inspired narrow shop houses, batched by material per street edge.
var arrival := false
var batches := {}
static var cube: BoxMesh
static var materials := {}
const PALETTE := [Color("d5b873"), Color("81aca0"), Color("c8947d"), Color("b6c3ab"), Color("d1c7aa"), Color("88aeb9")]

func _ready() -> void:
	if cube == null:
		cube = BoxMesh.new()
	for i in 6:
		var x: float = [-13.0, -9.7, -6.4, 6.4, 9.7, 13.0][i]
		house(x, 4.6 + (i % 3) * 0.85, PALETTE[i], i)
	# Cables follow the facades, behind the playable sidewalk instead of over the race.
	for y in [4.25, 4.45, 4.6]:
		for i in 16:
			var x := -15.0 + i * 1.875
			var next := x + 1.875
			var sag := sin(float(i) / 16.0 * PI) * 0.45
			box(Vector3((x + next) * 0.5, y - sag, 2.45), Vector3(1.9, 0.025, 0.025), Color("454d4b"))
	for x in [-15.0, 15.0]:
		box(Vector3(x, 2.5, 2.45), Vector3(0.15, 5, 0.15), Color("7e8278"))
	if arrival:
		box(Vector3(0, 0.005, 4.9), Vector3(10.0, 0.01, 2.2), Color("c4ae8b"))
	flush()

func house(x: float, height: float, color: Color, index: int) -> void:
	var dark := Color("344f50")
	var cream := Color("e8dfc7")
	box(Vector3(x, height * 0.5, 0), Vector3(3.05, height, 3.8), color)
	box(Vector3(x, height + 0.08, 0), Vector3(3.25, 0.16, 4.0), cream)
	box(Vector3(x, 1.0, 1.94), Vector3(2.55, 1.85, 0.10), dark)
	if arrival and index == 3:
		# Open market counter facing the finish, with shallow trays of produce.
		box(Vector3(x, 0.46, 2.85), Vector3(2.65, 0.88, 0.85), Color("976947"))
		box(Vector3(x, 0.94, 2.85), Vector3(2.78, 0.12, 0.95), cream)
		for tray in 3:
			var tray_x := x - 0.86 + tray * 0.86
			box(Vector3(tray_x, 1.06, 2.96), Vector3(0.78, 0.17, 0.53), Color("976947"))
			for fruit in 6:
				box(Vector3(tray_x - 0.23 + (fruit % 3) * 0.23, 1.18, 2.84 + floori(fruit / 3.0) * 0.23), Vector3(0.2, 0.2, 0.2), [Color("e9ab58"), Color("8fa455"), Color("bf6553")][tray])
	else:
		for row in 7:
			box(Vector3(x, 0.25 + row * 0.22, 2.02), Vector3(2.45, 0.035, 0.05), Color("7b8c82"))
	var awning_color := Color("b75b49") if index % 2 == 0 else Color("438879")
	box(Vector3(x, 2.05, 2.25), Vector3(3.2, 0.16, 0.85), awning_color)
	box(Vector3(x, 2.36, 2.0), Vector3(2.85, 0.44, 0.13), Color("efe2ba"))
	var titles := [tr("NOODLES"), tr("COFFEE"), tr("REPAIRS"), tr("MARKET"), tr("BAKERY"), tr("GROCER")]
	label(titles[index], Vector3(x, 2.36, 2.09), 40, 0.009, dark)
	for level in range(1, 3 if height > 5.5 else 2):
		var y := 2.9 + (level - 1) * 1.65
		box(Vector3(x, y + 0.3, 1.94), Vector3(2.25, 1.05, 0.1), dark)
		box(Vector3(x, y - 0.38, 2.15), Vector3(2.65, 0.13, 0.65), cream)
		box(Vector3(x, y - 0.05, 2.48), Vector3(2.6, 0.06, 0.05), dark)
		for bar in 7:
			box(Vector3(x - 1.2 + bar * 0.4, y - 0.2, 2.48), Vector3(0.035, 0.4, 0.035), dark)
		box(Vector3(x + 1.0, y + 0.7, 2.05), Vector3(0.65, 0.38, 0.32), cream)
		box(Vector3(x + 1.0, y + 0.7, 2.23), Vector3(0.43, 0.22, 0.025), Color("7b8c82"))
	box(Vector3(x + 0.6, height + 0.35, -0.6), Vector3(0.9, 0.5, 1.1), Color("8b9f9a"))
func label(text: String, at: Vector3, font_size: int, pixel_size: float, color := Color("fff2cd")) -> void:
	var sign := Label3D.new()
	sign.text = text
	sign.font_size = font_size
	sign.pixel_size = pixel_size
	sign.modulate = color
	sign.outline_size = 0
	sign.position = at
	add_child(sign)

func box(at: Vector3, size: Vector3, color: Color) -> void:
	if not batches.has(color):
		batches[color] = []
	batches[color].append(Transform3D(Basis.from_scale(size), at))

func flush() -> void:
	for color: Color in batches:
		if not materials.has(color):
			var material := StandardMaterial3D.new()
			material.albedo_color = color
			material.roughness = 0.9
			materials[color] = material
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = cube
		multi.instance_count = batches[color].size()
		for i in multi.instance_count:
			multi.set_instance_transform(i, batches[color][i])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multi
		instance.material_override = materials[color]
		if color == Color("c4ae8b"):
			instance.material_override = preload("res://scripts/minigames/street/street_ground.gd").material("terracotta")
		if color in [Color("454d4b"), Color("344f50"), Color("7b8c82"), Color("285f58")]:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
	batches.clear()
