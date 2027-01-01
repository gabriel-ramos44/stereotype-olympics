extends Node3D
## One player's fenced station: the belt, the machine with the current order and the pile of finished boxes.
const Kit = preload("res://scripts/prototypes/factory/kit.gd")
const Layout = preload("res://scripts/prototypes/factory/layout.gd")
const MACHINE := Vector3(0, 0, -0.9)
const MACHINE_REACH := 1.1
const PILE := Vector3(-1.5, 0, -1.5)
const PILE_REACH := 1.35
const BELT_Z := 1.6
const BELT_REACH := 1.05
const SPACING := 0.75
const END := 2.15
## Seconds holding the button to pull the junk out, and the time without a new jam afterwards.
const CLEAR_TIME := 1.0
const SHIELD := 4.0
const SPAWN := Vector3(0, 0.02, 0.35)
enum Feed {WRONG, FILLED, BOXED}

class Part:
	var kind := 0
	var x := 0.0
	var node: MeshInstance3D

var slot := 0
var color := Color.WHITE
## The same lists for every station.
var sequence: Array[int] = []
var orders: Array[Array] = []
var parts: Array[Part] = []
var next_part := 0
var order := 0
var filled: Array[bool] = [false, false, false]
var jammed := false
var clearing := 0.0
var shield := 0.0
var pile := 0
var made := 0
var body := StaticBody3D.new()
var gate := Node3D.new()
var gate_shape: CollisionShape3D
var pile_shape: CollisionShape3D
var pile_boxes: Array[MeshInstance3D] = []
var junk: MeshInstance3D
var lamp: MeshInstance3D
var sign_label := Label3D.new()

func setup(owner_slot: int, count: int, distance: float, tint: Color) -> void:
	slot = owner_slot
	color = tint
	transform = Layout.station(slot, count, distance)
	add_child(body)
	var half := Layout.WIDTH * 0.5
	var deep := Layout.DEPTH * 0.5
	Kit.block(self, Vector3(Layout.WIDTH, 0.04, Layout.DEPTH), Vector3(0, 0.02, 0), color.lerp(Color("93a1ad"), 0.3))
	Kit.block(self, Vector3(Layout.WIDTH, 0.5, 0.8), Vector3(0, 0.25, BELT_Z), Color("3a4656"))
	Kit.block(self, Vector3(Layout.WIDTH, 0.04, 0.62), Vector3(0, 0.52, BELT_Z), Color("232c38"))
	Kit.wall(body, Vector3(Layout.WIDTH, 3, 0.8), Vector3(0, 1.5, BELT_Z))
	for side in [-1.0, 1.0]:
		build_fence(self, Vector3(side * half, 0, -deep), Vector3(side * half, 0, deep), Color("dfe6ec"))
		Kit.wall(body, Vector3(0.12, 3, Layout.DEPTH), Vector3(side * half, 1.5, 0))
	add_child(gate)
	build_fence(gate, Vector3(-half, 0, -deep), Vector3(half, 0, -deep), color)
	gate_shape = Kit.wall(body, Vector3(Layout.WIDTH, 3, 0.12), Vector3(0, 1.5, -deep))
	Kit.block(self, Vector3(1.2, 0.9, 0.7), MACHINE + Vector3.UP * 0.45, color)
	Kit.block(self, Vector3(0.8, 0.14, 0.44), MACHINE + Vector3.UP * 0.95, Color("232c38"))
	Kit.wall(body, Vector3(1.2, 3, 0.7), MACHINE + Vector3.UP * 1.5)
	lamp = Kit.block(self, Vector3.ONE * 0.2, MACHINE + Vector3(0.48, 1.0, 0), Color("3fbf6f"))
	junk = Kit.block(self, Vector3(0.62, 0.5, 0.5), MACHINE + Vector3.UP * 1.15, Color("4a3b30"))
	junk.rotation = Vector3(0.4, 0.5, 0.3)
	Kit.block(self, Vector3(1.1, 0.08, 1.1), PILE + Vector3.UP * 0.06, Color("8a6238"))
	pile_shape = Kit.wall(body, Vector3(1.04, 3, 1.04), PILE + Vector3.UP * 1.5)
	sign_label.position = Vector3(half, 1.75, -deep)
	sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign_label.font = preload("res://scripts/ui/sports_theme.gd").DISPLAY
	sign_label.font_size = 96
	sign_label.pixel_size = 0.009
	sign_label.outline_size = 30
	sign_label.outline_modulate = Color("17304f")
	sign_label.modulate = color.lightened(0.35)
	sign_label.no_depth_test = true
	add_child(sign_label)

func build_fence(parent: Node3D, from: Vector3, to: Vector3, tint: Color) -> void:
	var length := from.distance_to(to)
	var along := Basis.looking_at(to - from)
	for height in [0.45, 0.9]:
		Kit.block(parent, Vector3(0.07, 0.07, length), (from + to) * 0.5 + Vector3.UP * height, tint).basis = along
	var posts := ceili(length / 0.75)
	for i in posts + 1:
		Kit.block(parent, Vector3(0.08, 0.95, 0.08), from.lerp(to, float(i) / posts) + Vector3.UP * 0.475, tint)

func reset(belt_sequence: Array[int], order_list: Array[Array]) -> void:
	sequence = belt_sequence
	orders = order_list
	order = 0
	filled.assign([false, false, false])
	made = 0
	shield = 0.0
	set_jam(false)
	set_pile(0)
	show_score(0)

## Every round starts with the same full belt for everyone.
func load_belt(first: int) -> void:
	for part in parts:
		part.node.queue_free()
	parts.clear()
	next_part = first
	var x := -END + SPACING
	while x <= END:
		add_part(x)
		x += SPACING

func add_part(x: float) -> void:
	var part := Part.new()
	part.kind = sequence[next_part % sequence.size()]
	next_part += 1
	part.x = x
	part.node = Kit.part(part.kind)
	part.node.position = Vector3(x, 0.76, BELT_Z)
	add_child(part.node)
	parts.append(part)
	last_x = x

var last_x := 0.0

func tick(delta: float, speed: float) -> void:
	shield = maxf(0.0, shield - delta)
	last_x -= speed * delta
	for part: Part in parts.duplicate():
		part.x -= speed * delta
		part.node.position.x = part.x
		if part.x < -END:
			take(part)
	while last_x <= END - SPACING:
		add_part(last_x + SPACING)

func take(part: Part) -> void:
	parts.erase(part)
	part.node.queue_free()

func nearest_part(local: Vector3) -> Part:
	var best: Part
	var closest := BELT_REACH
	for part in parts:
		var distance := Vector2(part.x - local.x, BELT_Z - local.z).length()
		if distance < closest:
			closest = distance
			best = part
	return best

func near_machine(local: Vector3) -> bool:
	return Vector2(local.x - MACHINE.x, local.z - MACHINE.z).length() < MACHINE_REACH

func needs(kind: int) -> bool:
	for i in 3:
		if not filled[i] and orders[order % orders.size()][i] == kind:
			return true
	return false

func feed(kind: int) -> Feed:
	if not needs(kind):
		set_jam(true)
		return Feed.WRONG
	filled[orders[order % orders.size()].find(kind)] = true
	if false in filled:
		return Feed.FILLED
	order += 1
	filled.assign([false, false, false])
	made += 1
	set_pile(pile + 1)
	return Feed.BOXED

func set_jam(value: bool) -> void:
	jammed = value
	clearing = 0.0
	junk.visible = value

## Returns true when thrown junk stops the machine.
func strike() -> bool:
	if jammed or shield > 0.0:
		return false
	set_jam(true)
	return true

func clear_jam(delta: float) -> void:
	clearing += delta
	if clearing >= CLEAR_TIME:
		set_jam(false)
		shield = SHIELD

func set_pile(value: int) -> void:
	pile = value
	while pile_boxes.size() < pile:
		var i := pile_boxes.size()
		var item := Kit.box()
		item.position = PILE + Vector3((i % 2 - 0.5) * 0.52, 0.32 + (i / 4) * 0.44, ((i / 2) % 2 - 0.5) * -0.52)
		add_child(item)
		pile_boxes.append(item)
	while pile_boxes.size() > pile:
		pile_boxes.pop_back().queue_free()
	pile_shape.set_deferred("disabled", pile == 0)

func open_gate(value: bool) -> void:
	gate_shape.set_deferred("disabled", value)

func show_score(value: int) -> void:
	sign_label.text = str(value)

func machine_top() -> Vector3:
	return to_global(MACHINE + Vector3.UP * 1.1)

func present(delta: float, opened: bool) -> void:
	gate.position.y = move_toward(gate.position.y, -1.05 if opened else 0.0, delta * 4.0)
	lamp.material_override = Kit.paint(Color("ef3b2c") if jammed else (Color("5fd0ff") if shield > 0.0 else Color("3fbf6f")))
