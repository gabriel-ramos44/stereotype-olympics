extends Node3D
## Looks of one station: pad, fences, belt, press, gate, lamp and junk. The station tells it the state; it decides nothing.
const Kit = preload("res://scripts/prototypes/factory/kit.gd")
const Layout = preload("res://scripts/prototypes/factory/layout.gd")
const READY := Color("2fd45f")
const JAMMED := Color("ff3b2a")
const SAFE := Color("38a8ff")
const RAM_UP := 0.90
const RAM_DOWN := 0.755
const GATE_DROP := -1.05
static var _glow: GradientTexture2D
var gate: MeshInstance3D
var ram: MeshInstance3D
var lamp: MeshInstance3D
var junk: MeshInstance3D
var bubble: MeshInstance3D
var halo := MeshInstance3D.new()
var halo_paint := StandardMaterial3D.new()
var belt_paint := ShaderMaterial.new()
var epoxy := ShaderMaterial.new()
var travel := 0.0
var state := Color.BLACK
var clock := 0.0
var motion: Tween

func setup(tint: Color, machine: Vector3, belt_z: float) -> void:
	add_child(Kit.piece("station", tint))
	var pad := MeshInstance3D.new()
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(Layout.WIDTH, Layout.DEPTH)
	pad.mesh = floor_mesh
	pad.position.y = 0.012
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	epoxy.shader = preload("res://scripts/prototypes/factory/factory_pad.gdshader")
	epoxy.set_shader_parameter("grain_map", Kit.GRAIN)
	epoxy.set_shader_parameter("shade_map", load(Kit.MODELS + "pad_shade.res"))
	epoxy.set_shader_parameter("tint", tint)
	epoxy.set_shader_parameter("size", floor_mesh.size)
	pad.material_override = epoxy
	add_child(pad)
	var belt := MeshInstance3D.new()
	var band := PlaneMesh.new()
	band.size = Vector2(Layout.WIDTH - 0.12, 0.62)
	belt.mesh = band
	belt.position = Vector3(0, 0.515, belt_z)
	belt_paint.shader = preload("res://scripts/prototypes/factory/factory_belt.gdshader")
	belt.material_override = belt_paint
	add_child(belt)
	gate = Kit.piece("gate", tint)
	add_child(gate)
	ram = Kit.piece("ram", tint)
	ram.position = machine + Vector3.UP * RAM_UP
	add_child(ram)
	lamp = Kit.piece("lamp", READY)
	lamp.position = machine + Vector3(0.43, 1.25, 0)
	lamp.scale = Vector3.ONE * 1.25
	add_child(lamp)
	junk = Kit.piece("junk")
	junk.position = machine + Vector3(-0.08, 0.86, 0.12)
	junk.visible = false
	add_child(junk)
	var shell := SphereMesh.new()
	shell.radius = 1.0
	shell.height = 2.0
	shell.radial_segments = 24
	shell.rings = 12
	bubble = MeshInstance3D.new()
	bubble.mesh = shell
	bubble.position = machine + Vector3.UP * 0.62
	bubble.scale = Vector3(0.92, 0.95, 0.72)
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var film := ShaderMaterial.new()
	film.shader = preload("res://scripts/prototypes/factory/factory_shield.gdshader")
	film.set_shader_parameter("tint", SAFE)
	bubble.material_override = film
	bubble.visible = false
	add_child(bubble)
	build_halo(lamp.position + Vector3.UP * 0.12)

func build_halo(at: Vector3) -> void:
	if _glow == null:
		_glow = GradientTexture2D.new()
		_glow.width = 64
		_glow.height = 64
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1, 0.5)
		_glow.gradient = Gradient.new()
		_glow.gradient.offsets = PackedFloat32Array([0, 0.3, 1])
		_glow.gradient.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	var card := QuadMesh.new()
	card.size = Vector2.ONE * 0.75
	halo.mesh = card
	halo.position = at
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	halo_paint.billboard_keep_scale = true
	halo_paint.no_depth_test = true
	halo_paint.albedo_texture = _glow
	halo.material_override = halo_paint
	add_child(halo)

func move_belt(distance: float) -> void:
	travel = fposmod(travel + distance, 7.5)
	belt_paint.set_shader_parameter("travel", travel)

func stamp() -> void:
	ram.position.y = RAM_UP
	var press := create_tween()
	press.tween_property(ram, "position:y", RAM_DOWN, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	press.tween_property(ram, "position:y", RAM_UP, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## A new box drops into its place on the pile.
static func settle(item: Node3D) -> void:
	item.scale = Vector3.ONE * 0.4
	item.create_tween().tween_property(item, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func show_jam(value: bool, facing: float) -> void:
	junk.rotation.y = facing
	if junk.visible == value:
		return
	junk.visible = value
	if value:
		ram.position.y = RAM_UP
		junk.scale = Vector3.ONE * 0.6
		if motion:
			motion.kill()
		motion = create_tween()
		motion.tween_property(junk, "scale", Vector3.ONE * 1.15, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func present(delta: float, opened: bool, jammed: bool, shielded: bool, clearing: float) -> void:
	var goal := GATE_DROP if opened else 0.0
	if gate.position.y != goal:
		gate.position.y = move_toward(gate.position.y, goal, delta * 4.0)
		gate.visible = gate.position.y > GATE_DROP + 0.01
	# The protection only matters while parts can fly.
	var safe := shielded and not jammed and not opened
	var next := JAMMED if jammed else (SAFE if safe else READY)
	if next != state:
		state = next
		lamp.material_override = Kit.paint(state)
		halo_paint.albedo_color = state
		halo.scale = Vector3.ONE
		bubble.visible = safe
		epoxy.set_shader_parameter("alarm", 0.0)
		junk.rotation.z = 0.0
	if jammed:
		clock += delta
		halo.scale = Vector3.ONE * (2.1 + 0.5 * sin(clock * 9.0))
		epoxy.set_shader_parameter("alarm", 0.62 + 0.30 * sin(clock * 9.0))
		# Shaking loose while the button is held.
		junk.rotation.z = 0.07 * sin(clock * 40.0) if clearing > 0.0 else 0.0
