extends Node3D
## Static Vietnamese-inspired narrow shop houses, batched by material per street edge.
const Details = preload("res://scripts/minigames/street/street_shop_details.gd")
var details := Details.new()
var arrival := false
var batches := {}
static var cube: BoxMesh
static var materials := {}
const PALETTE := [Color("e5ac46"), Color("64b8a4"), Color("e19a66"), Color("efb853"), Color("f3ce82"), Color("88aeb9")]

func _ready() -> void:
	if cube == null:
		cube = BoxMesh.new()
	for i in 6:
		var x: float = [-13.0, -9.7, -6.4, 6.4, 9.7, 13.0][i]
		house(x, 4.6 + (i % 3) * 0.85, PALETTE[i], i)
	if arrival:
		details.festoon(1.4,3.35)
		details.festoon(-1.6,3.55)
		box(Vector3(0, 0.005, 4.9), Vector3(10.0, 0.01, 2.2), Color("c4ae8b"))
		market_interior()
	details.flush(self)
	flush()

func market_interior() -> void:
	# Open-front hall: a solid rear wall closes the view, with a clear central aisle.
	var cream := Color("e8dfc7")
	var teal := Color("438879")
	var wood := Color("976947")
	box(Vector3(0, 0.005, 0), Vector3(10.0, 0.01, 10), Color("c4ae8b"))
	box(Vector3(0, 2.1, -4.9), Vector3(10, 4.2, 0.25), Color("e19a66"))
	box(Vector3(0, 0.55, -4.72), Vector3(10, 1.1, 0.12), teal)
	box(Vector3(0, 4.24, -4.1), Vector3(10.4, 0.18, 2.0), cream)
	for side in [-1.0, 1.0]:
		box(Vector3(side * 4.8, 2.0, -0.8), Vector3(0.22, 4, 8), cream)
		for z in [-3.2, -0.4, 2.3]:
			market_stall(Vector3(side * 3.3, 0, z), wood, Details.JADE.lightened(0.16) if z < 0 else Details.CORAL)
		# Low stalls occupy the outer corners without masking the finish line.
		market_stall(Vector3(side * 17.0, 0, 3.5), wood, teal)
		for z in [2.0, 3.1]:
			box(Vector3(side * 17.8, 0.36, z), Vector3(0.72, 0.72, 0.65), wood)
			box(Vector3(side * 17.8, 0.75, z), Vector3(0.76, 0.08, 0.69), cream)
	for x in [-3.2, 0.0, 3.2]:
		box(Vector3(x, 2.1, -4.7), Vector3(2.25, 1.45, 0.08), Color("344f50"))
		for shelf in 3:
			box(Vector3(x, 1.55 + shelf * 0.48, -4.4), Vector3(2.3, 0.07, 0.6), cream)
			for jar in 5:
				box(Vector3(x - 0.85 + jar * 0.42, 1.75 + shelf * 0.48, -4.4), Vector3(0.24, 0.32, 0.26), teal if shelf % 2 == 0 else Color("e5ac46"))

func market_stall(at: Vector3, wood: Color, canopy: Color) -> void:
	box(at + Vector3(0, 0.48, 0), Vector3(2.25, 0.96, 1.2), wood)
	box(at + Vector3(0, 1.0, 0), Vector3(2.4, 0.12, 1.3), Color("e8dfc7"))
	details.canopy(at+Vector3(0,2.27,-0.27),2.55,canopy)
	for x in [-1.05, 1.05]:
		box(at + Vector3(x, 1.65, -0.5), Vector3(0.07, 1.4, 0.07), wood)
	details.produce(at+Vector3(0,1.13,0.14),int(at.z+at.x))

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
		details.produce(Vector3(x,1.07,2.96),1)
	else:
		for row in 7:
			box(Vector3(x, 0.25 + row * 0.22, 2.02), Vector3(2.45, 0.035, 0.05), Color("7b8c82"))
	var awning_color := Details.CORAL if index % 2 == 0 else Details.JADE.lightened(0.15)
	details.canopy(Vector3(x,2.03,2.52),3.12,awning_color,index==1 or not arrival)
	for side in [-1,1]:
		details.piece(Vector3(x+side*1.42,height*0.5,1.96),Vector3(0.18,height,0.20),cream)
		details.piece(Vector3(x+side*1.43,height+0.27,0),Vector3(0.15,0.30,3.9),color)
	details.piece(Vector3(x,height+0.26,1.87),Vector3(3.15,0.26,0.20),color)
	if index in [2,4] and arrival:
		details.flag(Vector3(x-0.45,2.68,2.98))
	if not arrival:
		details.planter(Vector3(x,height+0.2,1.77),Details.PINK)
	box(Vector3(x, 2.36, 2.0), Vector3(2.85, 0.44, 0.13), Color("efe2ba"))
	var titles := [tr("NOODLES"), tr("COFFEE"), tr("REPAIRS"), tr("MARKET"), tr("BAKERY"), tr("GROCER")]
	label(titles[index], Vector3(x, 2.36, 2.09), 40, 0.009, dark)
	for level in range(1, 3 if height > 5.5 else 2):
		var y := 2.9 + (level - 1) * 1.65
		box(Vector3(x, y + 0.3, 1.94), Vector3(2.25, 1.05, 0.1), dark)
		box(Vector3(x, y - 0.38, 2.15), Vector3(2.65, 0.13, 0.65), cream)
		box(Vector3(x, y - 0.05, 2.48), Vector3(2.6, 0.06, 0.05), dark)
		for side in [-1,1]:
			var panel := Vector3(x+side*0.93,y+0.31,2.05)
			details.piece(panel,Vector3(0.53,1.13,0.09),Details.JADE)
			for slat in 7:
				details.piece(panel+Vector3(0,slat*0.14-0.42,0.06),Vector3(0.44,0.07,0.05),Color("479f88"))
		details.planter(Vector3(x+0.42,y-0.14,2.58),Details.PINK if index%2==0 else Details.GOLD)
		for bar in 7:
			box(Vector3(x - 1.2 + bar * 0.4, y - 0.2, 2.48), Vector3(0.035, 0.4, 0.035), dark)
		box(Vector3(x + 1.0, y + 0.7, 2.05), Vector3(0.65, 0.38, 0.32), cream)
		box(Vector3(x + 1.0, y + 0.7, 2.23), Vector3(0.43, 0.22, 0.025), Color("7b8c82"))
	if index % 3 == 0 or not arrival:
		details.tiled_roof(Vector3(x,height+0.19,0))
	else:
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
