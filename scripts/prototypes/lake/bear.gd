extends Node3D
## The bear as it is seen. The arena moves this node along the announced way; the model inside bursts out of the lake
## before the ice and dives back after it, so it never crosses the beach.
const Scenery = preload("res://scripts/prototypes/lake/scenery.gd")
const DEEP := -2.3
## Metres before the ice where it comes out, and after it where it is gone.
const LEAP := 2.3
const STEP := 2.0
const SPEED := 9.0

signal surfaced(at: Vector3)
signal stepped(at: Vector3)

var model: Node3D
var enters := 0.0
var leaves := 0.0
var way := Vector3.FORWARD
var origin := Vector3.ZERO
var next_step := 0.0
var wet := true
## The round is over and the arena no longer moves it, so it leaves by itself.
var loose := false

func _init() -> void:
	model = load(Scenery.MODELS + "bear.scn").instantiate()
	var mesh: MeshInstance3D = model.get_node("Skeleton/Model")
	mesh.material_override = Scenery.solid()
	mesh.extra_cull_margin = 1.0
	add_child(model)
	var player: AnimationPlayer = model.get_node("AnimationPlayer")
	player.play("run")
	visibility_changed.connect(func(): player.active = visible)

## First and last metre of ice on the way, measured from the start of the run.
func prepare(from: Vector2, to: Vector2, ice: Node3D) -> void:
	var along := (to - from).normalized()
	origin = Vector3(from.x, 0, from.y)
	way = Vector3(along.x, 0, along.y)
	var length := from.distance_to(to)
	enters = length * 0.5
	leaves = enters
	for i in int(length / 0.2):
		var plate: Object = ice.plate_at(from + along * i * 0.2)
		if plate and plate.state != ice.HOLE:
			enters = minf(enters, i * 0.2)
			leaves = maxf(leaves, i * 0.2)
	next_step = enters
	wet = true
	loose = false
	position = origin
	model.hide()

func entrance() -> Vector3:
	return origin + way * (enters - 1.0) + Vector3.UP * Scenery.WATER

func _process(delta: float) -> void:
	if not visible:
		return
	if loose:
		position += way * SPEED * delta
	var run := (position - origin).dot(way)
	var before := clampf((enters + 0.3 - run) / LEAP, 0.0, 1.0)
	var after := clampf((run - leaves - 0.2) / LEAP, 0.0, 1.0)
	var out := maxf(before, after)
	model.position.y = DEEP * out * out + 0.55 * sin(PI * minf(1.0, out * 1.5))
	model.rotation.x = 0.75 * sin(PI * before) - 0.9 * after
	model.visible = out < 0.97
	var under := model.position.y < -0.75
	if under != wet:
		wet = under
		surfaced.emit(Vector3(position.x, Scenery.WATER, position.z) + way * 0.4)
	if run >= next_step and run < leaves:
		next_step = run + STEP
		stepped.emit(position)
