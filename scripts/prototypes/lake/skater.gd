extends "res://scripts/characters/contact/push_actor.gd"
## Shared pushing character that slides when pushed and may hold one bottle. The arena reads the commands and decides what they do.
const CarryPose = preload("res://scripts/prototypes/factory/worker.gd").CarryPose
const Props = preload("res://scripts/prototypes/lake/props.gd")
## A press that finds nothing keeps trying for a moment.
const BUFFER := 0.14
const SLIDE_BRAKE := 10.0
## Extra weight in the air, so a jump clears one missing plate and not two.
const FALL := 14.0

var slot := 0
var color := Color.WHITE
var score := 0
var wins := 0
## Rivals that fell because of this one.
var sunk := 0
var steer := Vector3.ZERO
## Point of the floor under the cursor.
var aim := Vector3.ZERO
var pour_held := false
var hit_left := 0.0
var vodka := 0
## Seconds until the hands can take a bottle again.
var numb := 0.0
var slide := Vector3.ZERO
## The last one who pushed, and for how long a fall is still the fault of that push.
var pusher := -1
var blame := 0.0
var fallen := false
var hands := Node3D.new()
var held: Node3D

func _ready() -> void:
	super()
	push_windup = 0.12
	push_recovery = 0.22
	push_cooldown = 1.35
	push_move_scale = 0.9
	add_child(hands)
	var skeleton: Skeleton3D = visual.find_child("Skeleton3D", true, false)
	var pose := CarryPose.new()
	pose.actor = self
	skeleton.add_child(pose)
	var head := BoneAttachment3D.new()
	head.bone_name = "Head"
	skeleton.add_child(head)
	var hat := Props.hat(color)
	hat.scale = Vector3.ONE / 0.48
	hat.position.y = 0.62
	head.add_child(hat)

func press_hit() -> void:
	hit_left = BUFFER

func press_jump() -> void:
	jump_buffer = BUFFER

func hold(amount: int) -> void:
	empty_hands()
	vodka = amount
	held = Props.bottle()
	held.position = Vector3(0, 1.0, 0.62)
	hands.add_child(held)

func empty_hands() -> void:
	vodka = 0
	if held:
		held.queue_free()
		held = null

func shove(direction: Vector3, speed: float, by: int) -> void:
	slide = direction * speed
	pusher = by
	blame = 1.2

func place(at: Vector3) -> void:
	fallen = false
	visible = true
	collision_layer = 2
	collision_mask = 3
	empty_hands()
	reset_at(at)
	stop()
	view_yaw = atan2(at.x, at.z)
	visual.rotation.y = view_yaw + PI

func stop() -> void:
	active = false
	steer = Vector3.ZERO
	move_input = Vector2.ZERO
	slide = Vector3.ZERO
	pour_held = false
	hit_left = 0.0
	numb = 0.0
	blame = 0.0

## Out of the round. The body no longer touches anyone.
func fall() -> void:
	empty_hands()
	stop()
	fallen = true
	collision_layer = 0
	collision_mask = 0
	play_clip("Jump")

func _physics_process(delta: float) -> void:
	if not active:
		return
	super(delta)
	if slide != Vector3.ZERO:
		move_and_collide(slide * delta)
		slide = slide.move_toward(Vector3.ZERO, SLIDE_BRAKE * delta)
	if not is_on_floor():
		velocity.y -= FALL * delta

func _process(delta: float) -> void:
	hands.rotation.y = visual.rotation.y
	if held:
		held.rotation.x = lerpf(held.rotation.x, 2.0 if pour_held else 0.0, 1.0 - exp(-18.0 * delta))
	if fallen and visible:
		position.y -= delta * 3.0
		visible = position.y > -2.6
