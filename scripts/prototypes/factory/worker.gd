extends "res://scripts/characters/contact/push_actor.gd"
## Shared pushing character with one part or a stack of boxes in the hands. The arena reads the commands and decides what they do.
const Kit = preload("res://scripts/prototypes/factory/kit.gd")
const PushPose = preload("res://scripts/characters/contact/push_pose.gd")
const LIFT := 0.3
## A press that finds nothing keeps trying for a moment.
const BUFFER := 0.14

var slot := 0
var color := Color.WHITE
var score := 0
## Junk that stopped a rival machine.
var hits := 0
## Boxes that came from a rival pile.
var stolen := 0
## Boxes that had no owner.
var found := 0
var part := -1
## The station whose pile each carried box came from, from the bottom up.
var boxes: Array[int] = []
var box: bool:
	get:
		return not boxes.is_empty()
var lifting := 0.0
var steer := Vector3.ZERO
var use_left := 0.0
var hit_left := 0.0
var use_held := false
## Station that the thrown part goes to.
var aim := -1
var hands := Node3D.new()
var held: Node3D

## Both arms in front while something is carried, over the walking animation.
class CarryPose extends PushPose:
	func _process_modification() -> void:
		var rig := get_skeleton()
		if rig == null or not is_instance_valid(actor) or actor.held == null or actor.knockdown_time > 0.0:
			return
		direction = actor.visual.global_basis.z.normalized()
		target = null
		apply_arm(rig, upper, lower, hand, -1.0, 1.0)
		apply_arm(rig, left_upper, left_lower, left_hand, 1.0, 1.0)

func _ready() -> void:
	super()
	push_windup = 0.12
	push_recovery = 0.22
	push_cooldown = 1.35
	push_move_scale = 0.90
	add_child(hands)
	var skeleton: Skeleton3D = visual.find_child("Skeleton3D", true, false)
	var pose := CarryPose.new()
	pose.actor = self
	skeleton.add_child(pose)
	var head := BoneAttachment3D.new()
	head.bone_name = "Head"
	skeleton.add_child(head)
	head.add_child(build_helmet())

## Everyone wears the colour of the own station.
func build_helmet() -> Node3D:
	var helmet := Node3D.new()
	var dome := SphereMesh.new()
	dome.radius = 0.29
	dome.height = 0.25
	dome.is_hemisphere = true
	var brim := CylinderMesh.new()
	brim.top_radius = 0.34
	brim.bottom_radius = 0.34
	brim.height = 0.05
	for mesh: Mesh in [dome, brim]:
		var item := MeshInstance3D.new()
		item.mesh = mesh
		item.material_override = Kit.paint(color)
		helmet.add_child(item)
	helmet.scale = Vector3.ONE / 0.48
	helmet.position = Vector3(0, 0.62, 0)
	return helmet

func press_use() -> void:
	use_left = BUFFER

func press_hit() -> void:
	hit_left = BUFFER

func hold_part(kind: int) -> void:
	empty_hands()
	part = kind
	show_held(Kit.part(kind))

func hold_box(home: int) -> void:
	if boxes.is_empty():
		empty_hands()
		show_held(Node3D.new())
	var item := Kit.box(Kit.CARDBOARD if home >= 0 else Kit.SPARE)
	item.position.y = boxes.size() * 0.44
	held.add_child(item)
	boxes.append(home)
	lifting = LIFT

func show_held(item: Node3D) -> void:
	held = item
	held.position = Vector3(0, 1.12, 0.66)
	hands.add_child(held)

func empty_hands() -> void:
	part = -1
	boxes.clear()
	lifting = 0.0
	if held:
		held.queue_free()
		held = null

func stop() -> void:
	use_left = 0.0
	hit_left = 0.0
	use_held = false
	steer = Vector3.ZERO
	active = false
	reset_at(position)

func _process(_delta: float) -> void:
	hands.rotation.y = visual.rotation.y
