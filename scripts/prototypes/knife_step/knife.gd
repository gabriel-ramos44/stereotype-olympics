extends Node3D
const Machete = preload("res://scripts/prototypes/knife_step/machete.gd")
var pivot: Node3D
var excluded: Array[RID] = []
var arm_reach := 0.64
const BLADE_ROOT := Machete.ROOT
const BLADE_TIP := Machete.TIP

static func material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.8
	return result

static func box(parent: Node3D, size: Vector3, at: Vector3, surface: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = surface
	mesh.position = at
	parent.add_child(mesh)
	return mesh

func _ready() -> void:
	pivot = Node3D.new()
	add_child(pivot)
	pivot.add_child(Machete.create())

func blade_base() -> Vector3:
	return pivot.to_global(BLADE_ROOT)

func blade_tip() -> Vector3:
	return pivot.to_global(BLADE_TIP)
