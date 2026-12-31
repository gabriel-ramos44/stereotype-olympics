extends CharacterBody3D
const Weapon = preload("res://scripts/prototypes/knife_step/knife.gd")
@export var look_sensitivity := 0.0025
@export var appearance: Resource
var team_id := 0
var is_player := true
var weapon: Node3D
var camera: Camera3D
var character: CharacterBody3D
var arm_pose: SkeletonModifier3D
var shoulder_body := Vector3.ZERO

func _ready() -> void:
	collision_layer = 4
	collision_mask = 5
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.7
	collision.shape = capsule
	collision.position.y = 0.85
	add_child(collision)
	camera = Camera3D.new()
	camera.position = Vector3(0, 1.64, -0.16)
	camera.near = 0.04
	camera.fov = 78
	add_child(camera)
	camera.current = is_player
	weapon = Weapon.new()
	weapon.position.y = 1.55
	add_child(weapon)
	weapon.excluded.append(get_rid())
	wear(appearance if appearance != null else preload("res://scripts/characters/character_catalog.gd").for_slot("knife_step", team_id))

# Replace the visible character. The fighter, its weapon and its state remain.
func wear(look: Resource) -> void:
	appearance = look
	if character != null:
		character.free()
	character = preload("res://scripts/characters/contact/push_actor.gd").new()
	character.appearance = look
	add_child(character)
	character.collision_layer = 0
	character.collision_mask = 0
	character.set_physics_process(false)
	character.visual.rotation.y = PI
	character.push_pose.active = false
	var rig: Skeleton3D = character.visual.find_child("Skeleton3D", true, false)
	arm_pose = create_arm_pose()
	arm_pose.grip = weapon.pivot
	arm_pose.hide_head = is_player
	rig.add_child(arm_pose)
	var shoulder := rig.to_global(rig.get_bone_global_pose(arm_pose.upper).origin)
	var elbow := rig.to_global(rig.get_bone_global_pose(arm_pose.lower).origin)
	var wrist := rig.to_global(rig.get_bone_global_pose(arm_pose.hand).origin)
	shoulder_body = to_local(shoulder)
	weapon.arm_reach = (shoulder.distance_to(elbow) + elbow.distance_to(wrist)) * 0.90

func create_arm_pose() -> SkeletonModifier3D:
	return preload("res://scripts/prototypes/knife_step/grip_pose.gd").new()
