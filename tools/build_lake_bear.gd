extends RefCounted
## The bear: one smooth skin, a barrel tied to the back, a skeleton and the run. Runs towards -Z, like the rules expect.
const Forge = preload("res://tools/build_factory_forge.gd")
const Sculpt = preload("res://tools/build_lake_sculpt.gd")
const FUR := Color("b58058")
const DARK := Color("8a5c3c")
const LIGHT := Color("f0c792")
const PAW := Color("7a4828")
const INK := Color("22252f")
const WOOD := Color("d99a4e")
const WOOD_DARK := Color("b87a38")
const HOOP := Color("5d6b80")
const ROPE := Color("f0dfb8")
const CORAL := Color("ff6554")
## Seconds of one leap, with both front paws down once.
const STRIDE := 0.44
const KEYS := 16
enum {HIPS, CHEST, HEAD, TONGUE, BARREL, FRONT_L, FRONT_L2, FRONT_R, FRONT_R2, BACK_L, BACK_L2, BACK_R, BACK_R2}
const BONES := [
	["Hips", -1, Vector3(0, 0.86, 0.5)],
	["Chest", HIPS, Vector3(0, 0.9, -0.1)],
	["Head", CHEST, Vector3(0, 1.04, -0.72)],
	["Tongue", HEAD, Vector3(0.07, 0.88, -1.42)],
	["Barrel", CHEST, Vector3(0, 1.3, 0.1)],
	["FrontL", CHEST, Vector3(-0.34, 0.78, -0.46)], ["FrontL2", FRONT_L, Vector3(-0.37, 0.4, -0.44)],
	["FrontR", CHEST, Vector3(0.34, 0.78, -0.46)], ["FrontR2", FRONT_R, Vector3(0.37, 0.4, -0.44)],
	["BackL", HIPS, Vector3(-0.33, 0.78, 0.6)], ["BackL2", BACK_L, Vector3(-0.36, 0.4, 0.62)],
	["BackR", HIPS, Vector3(0.33, 0.78, 0.6)], ["BackR2", BACK_R, Vector3(0.36, 0.4, 0.62)],
]

static func body() -> Sculpt:
	var it := Sculpt.new()
	it.lump(Vector3(0, 0.84, 0.56), Vector3(0, 0.82, 0.1), 0.45, 0.48, FUR, HIPS)
	it.lump(Vector3(0, 0.82, 0.0), Vector3(0, 0.9, -0.5), 0.47, 0.44, FUR, CHEST)
	it.lump(Vector3(0, 0.62, 0.3), Vector3(0, 0.64, -0.4), 0.33, 0.33, FUR.lerp(LIGHT, 0.35), CHEST)
	it.lump(Vector3(0, 0.92, 1.03), Vector3(0, 0.96, 1.09), 0.1, 0.1, DARK, HIPS)
	# A head too big for the body.
	it.lump(Vector3(0, 1.0, -0.66), Vector3(0, 1.12, -1.0), 0.35, 0.41, FUR, HEAD)
	for side in [-1.0, 1.0]:
		it.lump(Vector3(side * 0.2, 1.0, -1.1), Vector3(side * 0.24, 1.02, -1.0), 0.22, 0.22, FUR, HEAD)
		it.lump(Vector3(side * 0.31, 1.47, -0.9), Vector3(side * 0.32, 1.49, -0.9), 0.12, 0.12, DARK, HEAD)
		it.lump(Vector3(side * 0.315, 1.475, -0.985), Vector3(side * 0.32, 1.48, -0.985), 0.06, 0.06, LIGHT, HEAD)
	it.lump(Vector3(0, 1.0, -1.2), Vector3(0, 1.0, -1.46), 0.23, 0.18, LIGHT, HEAD)
	it.lump(Vector3(0, 0.86, -1.18), Vector3(0, 0.85, -1.36), 0.14, 0.11, LIGHT, HEAD)
	for side in 2:
		var x := -1.0 if side == 0 else 1.0
		var front := FRONT_L + side * 2
		it.lump(Vector3(x * 0.32, 0.8, -0.46), Vector3(x * 0.37, 0.42, -0.44), 0.23, 0.165, FUR, front)
		it.lump(Vector3(x * 0.37, 0.4, -0.44), Vector3(x * 0.37, 0.18, -0.48), 0.16, 0.15, DARK, front + 1)
		it.lump(Vector3(x * 0.37, 0.13, -0.5), Vector3(x * 0.37, 0.12, -0.62), 0.16, 0.15, PAW, front + 1)
		var back := BACK_L + side * 2
		it.lump(Vector3(x * 0.3, 0.76, 0.58), Vector3(x * 0.36, 0.42, 0.62), 0.27, 0.18, FUR, back)
		it.lump(Vector3(x * 0.36, 0.4, 0.62), Vector3(x * 0.36, 0.18, 0.62), 0.165, 0.15, DARK, back + 1)
		it.lump(Vector3(x * 0.36, 0.13, 0.6), Vector3(x * 0.36, 0.12, 0.48), 0.16, 0.15, PAW, back + 1)
	it.skin(AABB(Vector3(-0.8, -0.12, -1.8), Vector3(1.6, 1.85, 3.1)), 0.05)
	return it

static func ball(it: Forge, at: Vector3, size: Vector3, color: Color, sides := 12) -> void:
	var kept := it.frame
	it.frame = it.frame * Transform3D(Basis.from_scale(size), at)
	var profile := []
	for i in 7:
		profile.append(Vector2(sin(PI * i / 6.0), -cos(PI * i / 6.0)))
	it.lathe(Vector3.ZERO, profile, color, sides)
	it.frame = kept

static func face() -> Forge:
	var it := Forge.new()
	it.gloss = 0.9
	ball(it, Vector3(0, 1.1, -1.62), Vector3(0.115, 0.085, 0.07), INK)
	# Sunglasses, because it is a beach day for everybody.
	for side in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, -side * 0.24) * Basis(Vector3.RIGHT, 0.3)
		it.gloss = 0.3
		it.extrude(Vector3(side * 0.2, 1.235, -1.365), Forge.rounded(Vector2(0.36, 0.27), 0.11), 0.07, CORAL, 0.02, turn)
		it.gloss = 1.0
		it.extrude(Vector3(side * 0.2, 1.235, -1.395) , Forge.rounded(Vector2(0.27, 0.18), 0.075), 0.07, INK, 0.015, turn)
		it.extrude(Vector3(side * 0.2 - 0.05, 1.262, -1.425), Forge.rounded(Vector2(0.09, 0.035), 0.015), 0.035, Color("dcefff"), 0.0, turn * Basis(Vector3.BACK, 0.5))
		it.gloss = 0.3
		it.pipe([Vector3(side * 0.37, 1.24, -1.3), Vector3(side * 0.44, 1.26, -1.1), Vector3(side * 0.43, 1.28, -0.9)], 0.032, CORAL, 6)
	it.box(Vector3(0, 1.25, -1.4), Vector3(0.1, 0.05, 0.05), CORAL, 0.015)
	return it

static func tongue() -> Forge:
	var it := Forge.new()
	it.gloss = 0.6
	ball(it, Vector3(0.09, 0.84, -1.5), Vector3(0.085, 0.035, 0.15), Color("f2707c"), 10)
	ball(it, Vector3(0.13, 0.78, -1.61), Vector3(0.085, 0.085, 0.045), Color("f2707c"), 10)
	return it

static func barrel() -> Forge:
	var it := Forge.new()
	var along := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.62, -0.42))
	it.frame = along
	var outline := [Vector2(0.34, 0.03), Vector2(0.4, 0.2), Vector2(0.43, 0.42), Vector2(0.43, 0.64), Vector2(0.4, 0.86), Vector2(0.34, 1.03)]
	var staves := 14
	for i in staves:
		var color: Color = [WOOD, WOOD_DARK, WOOD.lightened(0.1)][i * 5 % 3]
		for j in outline.size() - 1:
			var a := TAU * i / staves
			var b := TAU * (i + 0.93) / staves
			var low: Vector2 = outline[j]
			var high: Vector2 = outline[j + 1]
			var da := Vector3(sin(a), 0, cos(a))
			var db := Vector3(sin(b), 0, cos(b))
			it.facet([da * low.x + Vector3.UP * low.y, db * low.x + Vector3.UP * low.y, db * high.x + Vector3.UP * high.y, da * high.x + Vector3.UP * high.y], [da, db, db, da], color)
	it.drum(Vector3(0, 0.07, 0), 0.37, 0.92, WOOD_DARK.darkened(0.25), 14)
	it.gloss = 0.7
	for spot: Vector2 in [Vector2(0.14, 0.395), Vector2(0.34, 0.438), Vector2(0.66, 0.438), Vector2(0.86, 0.41)]:
		it.lathe(Vector3(0, spot.x, 0), [Vector2(spot.y - 0.04, 0), Vector2(spot.y + 0.012, 0), Vector2(spot.y + 0.012, 0.06), Vector2(spot.y - 0.04, 0.06)], HOOP, 16)
	# Pale drop on the side that the camera sees, and a tap at the back.
	it.frame = Transform3D.IDENTITY
	it.gloss = 0.0
	it.drum(Vector3(0, 2.045, 0.1), 0.075, 0.07, ROPE, 10)
	it.gloss = 0.8
	it.pipe([Vector3(0, 1.5, 0.6), Vector3(0, 1.5, 0.76), Vector3(0, 1.4, 0.78)], 0.045, Color("f0c04a"), 8)
	it.box(Vector3(0, 1.58, 0.7), Vector3(0.18, 0.035, 0.05), Color("f0c04a"), 0.012)
	return it

## Ropes around the belly.
static func ropes() -> Forge:
	var it := Forge.new()
	for z in [-0.2, 0.42]:
		var path := PackedVector3Array()
		for i in 20:
			var turn := TAU * i / 20.0
			var up := cos(turn)
			path.append(Vector3(sin(turn) * (0.5 if up < 0.55 else 0.46), 1.16 + up * (0.96 if up > 0.0 else 0.86), z))
		it.pipe(path, 0.04, ROPE, 6, true)
	return it

static func build() -> PackedScene:
	var skin := body()
	var solid := Forge.new()
	var owners := PackedInt32Array()
	for piece: Array in [[face(), HEAD], [tongue(), TONGUE], [barrel(), BARREL], [ropes(), CHEST]]:
		solid.append(piece[0], Transform3D.IDENTITY)
		while owners.size() < solid.points.size():
			# The upper half of the ropes jumps with the barrel.
			owners.append(BARREL if piece[1] == CHEST and solid.points[owners.size()].y > 1.25 else piece[1])
	# Everything shades everything else once, in the standing pose.
	var all := Forge.new()
	all.append(solid, Transform3D.IDENTITY)
	var first := all.points.size()
	all.points.append_array(skin.points)
	all.normals.append_array(skin.normals)
	all.colors.append_array(skin.colors)
	for i in skin.points.size():
		all.finish.append(Vector2(0.08, 0))
		all.samples.append(skin.points[i] + skin.normals[i] * 0.03)
	for i in skin.index:
		all.index.append(first + i)
	all.shade(0.4, 0.5, 24, false)
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for bone in owners:
		bones.append_array([bone, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])
	bones.append_array(skin.bones)
	weights.append_array(skin.weights)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = all.points
	arrays[Mesh.ARRAY_NORMAL] = all.normals
	arrays[Mesh.ARRAY_COLOR] = all.colors
	arrays[Mesh.ARRAY_TEX_UV] = all.finish
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = all.index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	print("BUILT bear triangles ", all.index.size() / 3, " size ", mesh.get_aabb().size.snappedf(0.01))
	var scene := Node3D.new()
	scene.name = "Bear"
	var skeleton := Skeleton3D.new()
	skeleton.name = "Skeleton"
	scene.add_child(skeleton)
	var binds := Skin.new()
	for bone: Array in BONES:
		var i := skeleton.add_bone(bone[0])
		skeleton.set_bone_parent(i, bone[1])
		var rest := Transform3D(Basis.IDENTITY, bone[2] - (BONES[bone[1]][2] if bone[1] >= 0 else Vector3.ZERO))
		skeleton.set_bone_rest(i, rest)
		skeleton.set_bone_pose_position(i, rest.origin)
		binds.add_bind(i, Transform3D(Basis.IDENTITY, -bone[2]))
	var model := MeshInstance3D.new()
	model.name = "Model"
	model.mesh = mesh
	model.skin = binds
	skeleton.add_child(model)
	model.skeleton = NodePath("..")
	var player := AnimationPlayer.new()
	player.name = "AnimationPlayer"
	scene.add_child(player)
	var library := AnimationLibrary.new()
	library.add_animation("run", run())
	player.add_animation_library("", library)
	for node: Node in [skeleton, model, player]:
		node.owner = scene
	var packed := PackedScene.new()
	packed.pack(scene)
	scene.free()
	return packed

## Gallop: the back gathers and stretches, the head stays ahead, and the barrel arrives late.
static func run() -> Animation:
	var clip := Animation.new()
	clip.length = STRIDE
	clip.loop_mode = Animation.LOOP_LINEAR
	var turns := {}
	for i in BONES.size():
		turns[i] = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(turns[i], "Skeleton:" + BONES[i][0])
	var lift := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(lift, "Skeleton:Hips")
	var hop := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(hop, "Skeleton:Barrel")
	var seat: Vector3 = BONES[BARREL][2] - BONES[CHEST][2]
	for key in KEYS + 1:
		var time := STRIDE * key / KEYS
		var a := TAU * key / KEYS
		clip.position_track_insert_key(lift, time, BONES[HIPS][2] + Vector3(0, 0.07 + 0.11 * sin(a), 0.04 * cos(a)))
		clip.position_track_insert_key(hop, time, seat + Vector3.UP * maxf(0.0, 0.09 * sin(a - 1.3)))
		turn(clip, turns[HIPS], time, 0.17 * cos(a))
		turn(clip, turns[CHEST], time, -0.26 * cos(a - 0.3))
		turn(clip, turns[HEAD], time, 0.17 * cos(a - 0.6), 0.0, 0.07 * sin(a))
		turn(clip, turns[TONGUE], time, 0.5 * cos(a - 1.4), 0.25 * sin(a))
		turn(clip, turns[BARREL], time, 0.08 * cos(a - 1.2), 0.0, 0.1 * sin(a))
		for side in 2:
			var late := 0.35 * side
			swing(clip, turns[FRONT_L + side * 2], turns[FRONT_L2 + side * 2], time, a - late, 0.95, 1.1)
			swing(clip, turns[BACK_L + side * 2], turns[BACK_L2 + side * 2], time, a + PI * 0.85 - late, 0.9, 0.9)
	return clip

static func turn(clip: Animation, track: int, time: float, x: float, y := 0.0, z := 0.0) -> void:
	clip.rotation_track_insert_key(track, time, Quaternion.from_euler(Vector3(x, y, z)))

static func swing(clip: Animation, upper: int, lower: int, time: float, a: float, reach: float, fold: float) -> void:
	turn(clip, upper, time, reach * cos(a))
	# The paw folds only while it comes forward.
	turn(clip, lower, time, -fold * maxf(0.0, -sin(a)))
