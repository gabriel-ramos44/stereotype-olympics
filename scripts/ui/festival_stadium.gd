extends Node3D
## Title scene only. Batch the repeated geometry by mesh, including spectator colors.
const Actor = preload("res://scripts/actor.gd")
const Catalog = preload("res://scripts/characters/character_catalog.gd")
const STARTS := [Vector3(0.25,0,-0.08), Vector3(1.09,0,-0.56), Vector3(1.92,0,-0.10)]
const SMEAR := 0.36
const COLORS := ["ff5944", "ffce49", "17b9ab", "fff3cd", "347fa8"]
var stand_angle := -0.46
var stand_origin := Vector3(-3.5,0,-3.4)
var eye := Vector3(0, 0.86, 4.2)
var eye_pitch := 4.0
var shadow_range := 9.0
var round_detail := Vector2i(10,6)
var camera := Camera3D.new()
var level := 0.0
var sun := DirectionalLight3D.new()
var lens := ShaderMaterial.new()
var rubber := ShaderMaterial.new()
var sky := ProceduralSkyMaterial.new()
var boxes := []
var rounds := []
var random := RandomNumberGenerator.new()
## Two venues overlap during a camera whip, so the last one restores the viewport.
static var venues := 0
static var previous_msaa: Viewport.MSAA

func _ready() -> void:
	if venues == 0:
		previous_msaa = get_viewport().msaa_3d
	venues += 1
	if previous_msaa == Viewport.MSAA_DISABLED:
		get_viewport().msaa_3d = Viewport.MSAA_2X
	random.seed = 720
	camera.position = eye
	level = eye_pitch
	camera.rotation_degrees.x = level
	camera.fov = 37
	add_child(camera)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	sky.sky_top_color = Color("007dff")
	sky.sky_horizon_color = Color("aadeff")
	sky.sky_curve = 0.215
	sky.sun_angle_max = 0
	environment.sky.sky_material = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d4e4ff")
	environment.ambient_light_energy = 0.46
	camera.environment = environment
	sun.rotation_degrees = Vector3(-56, -118, 0)
	sun.light_color = Color("ffebd8")
	sun.light_energy = 1.04
	sun.light_specular = 0.48
	sun.shadow_enabled = true
	sun.shadow_blur = 3.0
	sun.shadow_opacity = 0.82
	sun.directional_shadow_max_distance = shadow_range
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-21, -21, 0)
	fill.light_color = Color("fff4ea")
	fill.light_energy = 0.50
	fill.light_specular = 0.15
	add_child(fill)
	var filter := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	lens.shader = preload("res://scripts/ui/stadium_focus.gdshader")
	quad.material = lens
	filter.mesh = quad
	filter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	filter.position.z = -2
	camera.add_child(filter)
	track()
	grandstand()
	landscape()
	bunting()
	batch(boxes, BoxMesh.new())
	var sphere := SphereMesh.new()
	sphere.radial_segments = round_detail.x
	sphere.rings = round_detail.y
	batch(rounds, sphere)
	athletes()

func _exit_tree() -> void:
	venues -= 1
	if venues == 0:
		get_viewport().msaa_3d = previous_msaa

## Turn the camera part of the way, in degrees right and up, smearing the picture with it.
func lean(turn: Vector2, amount: float) -> void:
	camera.rotation_degrees = Vector3(level+turn.y*amount,-turn.x*amount,0)
	lens.set_shader_parameter("sweep",turn.normalized()*SMEAR*absf(amount))

## Whip away from this view. Cut to the next one when it finishes.
func leave(turn: Vector2, time := 0.34) -> Tween:
	var whip := create_tween()
	whip.tween_method(func(amount: float): lean(turn,amount),0.0,1.0,time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	return whip

## Finish the same whip on this view.
func arrive(turn: Vector2, time := 0.5) -> Tween:
	camera.make_current()
	lean(turn,-1.0)
	var whip := create_tween()
	whip.tween_method(func(amount: float): lean(turn,amount),-1.0,0.0,time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return whip

func piece(group: Array, at: Vector3, dimensions: Vector3, color: String, angle := 0.0) -> void:
	group.append([Transform3D(Basis(Vector3.UP, angle).scaled_local(dimensions), at), Color(color)])

func batch(items: Array, mesh: Mesh, foliage: Texture2D = null) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1
	if foliage:
		material.albedo_texture = foliage
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = 0.32
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.surface_set_material(0,material)
	var node := MultiMeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.multimesh = MultiMesh.new()
	node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	node.multimesh.use_colors = true
	node.multimesh.mesh = mesh
	node.multimesh.instance_count = items.size()
	for i in items.size():
		node.multimesh.set_instance_transform(i, items[i][0])
		var tint: Color = items[i][1]
		node.multimesh.set_instance_color(i, tint.srgb_to_linear().lerp(tint, 0.23))
	add_child(node)
	items.clear()

func track() -> void:
	piece(boxes, Vector3(0,-0.13,-6), Vector3(40,0.2,30), "85af45")
	var lanes := MeshInstance3D.new()
	lanes.name = "RunningTrack"
	var plane := PlaneMesh.new()
	plane.size = Vector2(25, 5.6)
	plane.subdivide_width = 63
	rubber.shader = preload("res://scripts/ui/stadium_track.gdshader")
	rubber.set_shader_parameter("aggregate",preload("res://assets/environment/track_rubber.res"))
	plane.material = rubber
	lanes.mesh = plane
	place_track(lanes)
	add_child(lanes)
	var lawn := MeshInstance3D.new()
	lawn.name = "Infield"
	var field := PlaneMesh.new()
	field.size = Vector2(24,14)
	field.subdivide_width = 47
	field.subdivide_depth = 27
	var turf := ShaderMaterial.new()
	turf.shader = preload("res://scripts/ui/stadium_turf.gdshader")
	turf.set_shader_parameter("track_inverse",lanes.transform.affine_inverse())
	turf.set_shader_parameter("bend",rubber.get_shader_parameter("bend"))
	turf.set_shader_parameter("half_width",plane.size.y*0.5)
	field.material = turf
	lawn.mesh = field
	lawn.position = Vector3(0,-0.015,-6)
	lawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lawn)

func place_track(lanes: MeshInstance3D) -> void:
	lanes.rotation.y = 0.64

# Camera faces down -Z. The baked foliage stands upright at its actual depth
# so that the focus pass and the railings occlude it like the source mesh.
func plant(items: Array, texture: Texture2D, at: Vector3, height: float, tint: String) -> void:
	var width := height*texture.get_width()/texture.get_height()
	piece(items,at+Vector3.UP*height*0.5,Vector3(width*random.randf_range(0.92,1.21),height,1),tint)

func landscape() -> void:
	const TREE = preload("res://assets/environment/stadium_tree.res")
	const BUSH = preload("res://assets/environment/stadium_bush.res")
	var plants := []
	for i in 10:
		var x := i*1.48-10.0
		var h := random.randf_range(2.3,2.94)+1.65*smoothstep(-4.0,0.7,x)+1.7*(1.0-smoothstep(-10.0,-7.4,x))
		plant(plants,TREE,Vector3(x,-0.4,random.randf_range(-14,-11.5)),h,"f6fddd" if i%2 else "c8f3f5")
		piece(rounds,Vector3(x,0.26,-12),Vector3(2.6,1.18,2.3),"568d58")
	batch(plants,QuadMesh.new(),TREE)
	for i in 14:
		var x := i*0.52-7.7
		var size := random.randf_range(0.55,1.02)
		plant(plants,BUSH,Vector3(x,-0.09,random.randf_range(-8.1,-7.2)),size,"f0fbc8")
	# A low, evenly spaced border keeps the plinth and banners visible.
	for i in 17:
		var base := stand_origin+Vector3(0.23+i*0.47,-0.045,-5.66).rotated(Vector3.UP,stand_angle)
		plant(plants,BUSH,base,random.randf_range(0.29,0.34),"d3edac")
	batch(plants,QuadMesh.new(),BUSH)
	for center in [Vector3(1.1,7.13,-15),Vector3(-3.3,3.13,-16),Vector3(2.1,4.28,-18)]:
		var scale_factor := 1.0 if center.y > 5 else 0.49
		for i in 7:
			var h: float = [0.56,1.04,1.40,1.18,0.83,1.06,0.55][i]
			piece(rounds,center+Vector3(i*0.42,h*0.32,0)*scale_factor,
				Vector3(1.14,h,1.0)*scale_factor,"fffafa")

func grandstand() -> void:
	var seats := rounds.size()
	var walls := boxes.size()
	for row in 6:
		var y := 1.25 + row*0.35
		var z := -6.5 - row*0.62
		piece(boxes, Vector3(6,y*0.5,z), Vector3(12,y,0.65), "b8a599" if row == 0 else "666175")
		for col in 24:
			var x := 0.35 + col*0.405
			var height := random.randf_range(0.32,0.54)
			var shade := 0.28 if x > 4.4 and row > 1 else 0.0
			piece(rounds, Vector3(x,y+0.11,z), Vector3(0.385,height,0.36), ["bd6556","cd9452","418681","ced6cb","435074"][random.randi_range(0,4)])
			rounds[-1][1] = rounds[-1][1].darkened(shade)
			piece(rounds, Vector3(x,y+height*0.65,z), Vector3.ONE*0.26, "e9ae7c" if col%3 else "8a5448")
			rounds[-1][1] = rounds[-1][1].darkened(shade)
	for h in [1.31, 1.67]:
		piece(boxes, Vector3(6,h,-6.08), Vector3(12,0.08,0.1), "fff4de")
	for i in 14:
		piece(boxes, Vector3(0.55+i*0.88,1.42,-6.08), Vector3(0.06,0.52,0.06), "fff4de")
		if i%2 == 0:
			for stripe in 3:
				var x := 0.21+i*0.88+stripe*0.322
				var drop := 0.12 if stripe == 1 else 0.0
				piece(boxes,Vector3(x,0.98-drop*0.5,-5.99),Vector3(0.324,1.03+drop,0.05),COLORS[2-stripe])

	# Concrete plinth, inset panels and roof framing share the stand batch.
	for i in 15:
		piece(boxes,Vector3(0.4+i*0.8,0.77,-6.15),Vector3(0.775,0.93,0.09),"d9c1aa" if i%2 else "d2b8a9")
	for h in [0.32,1.23]:
		piece(boxes,Vector3(6,h,-6.12),Vector3(12,0.1,0.22),"fff1da")
	for i in 4:
		var x := 5.0+i*2.15
		piece(boxes,Vector3(x,3.18,-8.65),Vector3(0.19,2.46,0.22),"e8ccb0")
		piece(boxes,Vector3(x,4.13,-8.54),Vector3(0.33,0.33,0.63),"bf8660")
	for i in 14:
		piece(boxes,Vector3(4.58+i*0.55,4.31,-8.51),Vector3(0.08,0.18,4.33),"df9840")
	for i in 4:
		piece(boxes,Vector3(8.14,4.21,-6.72-i*1.17),Vector3(7.22,0.11,0.09),"c18239")
	piece(boxes,Vector3(8.14,4.45,-8.55),Vector3(7.36,0.18,4.6),"ffc651")
	piece(boxes,Vector3(8.14,4.57,-8.55),Vector3(7.43,0.10,4.68),"fff5e6")
	var turn := Transform3D(Basis(Vector3.UP, stand_angle), stand_origin)
	for i in range(walls, boxes.size()):
		boxes[i][0] = turn * boxes[i][0]
	for i in range(seats, rounds.size()):
		rounds[i][0] = turn * rounds[i][0]

func bunting() -> void:
	var mesh := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for i in range(-1,11):
		var x := i*0.55
		var a := Vector3(x,2.91+0.054*x*x,-3)
		var b := Vector3(x+0.55,2.91+0.054*(x+0.55)**2,-3)
		var edge := Vector3.UP*0.031
		mesh.surface_set_color(Color("fff5df"))
		for p in [a,b,a+edge,b,b+edge,a+edge]:
			mesh.surface_add_vertex(p)
		var cloth := Color(COLORS[posmod(i,3)])
		var fold := a.lerp(b,0.46)+Vector3(0,-0.012,0.05)
		var tip := a.lerp(b,0.56)+Vector3(0,-0.33,0.04)
		for corner in [a.lerp(b,0.12),a.lerp(b,0.88)]:
			mesh.surface_set_color(cloth.lightened(0.16))
			mesh.surface_add_vertex(corner)
			mesh.surface_set_color(cloth.darkened(0.08))
			mesh.surface_add_vertex(fold)
			mesh.surface_set_color(cloth)
			mesh.surface_add_vertex(tip)
	mesh.surface_end()
	var flags := MeshInstance3D.new()
	flags.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flags.mesh = mesh
	add_child(flags)

func athletes() -> void:
	var footprints := PackedVector4Array()
	var source := preload("res://assets/characters/animation_rig.scn").instantiate()
	var player: AnimationPlayer = source.find_child("AnimationPlayer", true, false)
	var suited := preload("res://assets/characters/salaryman15.tscn").instantiate()
	suited.position = STARTS[0]
	suited.scale = Vector3.ONE*0.455
	suited.rotation_degrees.y = 18
	add_child(suited)
	suited.pose.material.set_shader_parameter("stadium_light",true)
	var suit_rig: Skeleton3D = suited.get_node("Scene/Root/Skeleton3D")
	var folded := folded_suit_pose(player.get_animation("Idle Fold Arms"),source.get_node("Scene/Root/Skeleton3D"))
	pose_athlete(suited.get_node("AnimationPlayer"),suit_rig,folded,footprints,true,suit_rig.get_node("Body").skin)
	suited.set_expression(Catalog.Appearance.FaceExpression.NEUTRAL)
	var actor := Actor.new()
	actor.appearance = Catalog.variant("indian_hero","original",true)
	actor.position = STARTS[1]
	add_child(actor)
	actor.set_physics_process(false)
	actor.collision_layer = 0
	actor.collision_mask = 0
	actor.visual.rotation_degrees.y = 14
	actor.visual.scale = Vector3.ONE * 0.455
	actor.face.material.set_shader_parameter("stadium_light",true)
	pose_athlete(actor.animator,actor.skeleton,player.get_animation("Idle Look Around").duplicate(),footprints,false,actor.skeleton.get_node("Body").skin)
	var surfer := preload("res://assets/characters/surfer15.tscn").instantiate() as Node3D
	surfer.position = STARTS[2]
	surfer.position.y += 0.0068 # Centre the breathing cycle on the track.
	surfer.scale = Vector3.ONE * 0.455
	surfer.rotation_degrees.y = -33
	add_child(surfer)
	var rig: Skeleton3D = surfer.get_node("Scene/Root/Skeleton3D")
	surfer.pose.material.set_shader_parameter("stadium_light",true)
	var tired := player.get_animation("Idle Tired").duplicate() as Animation
	preload("res://scripts/characters/arm_ik.gd").apply_tracks(tired,preload("res://assets/characters/idle_tired_arm.res"))
	# Lift the gaze without flattening the breathing motion of the original clip.
	var axis := rig.get_bone_global_rest(rig.find_bone("Head")).basis.inverse() * Vector3.RIGHT
	rotate_pose(tired,"Head",axis,-24)
	# The barefoot bind is flat in Idle. Turn each planted foot out in the
	# direction of its knee in this asymmetric stretch, around the sole normal.
	var skin: Skin = rig.get_node("Body").skin
	for side in ["Left","Right"]:
		var foot := rig.find_bone(side+"Foot")
		var up := skin.get_bind_pose(foot).basis * Vector3.UP
		rotate_pose(tired,side+"Foot",up,19.0 if side == "Left" else -48.0)
	pose_athlete(surfer.get_node("AnimationPlayer"),rig,tired,footprints,false,skin)
	surfer.set_expression(Catalog.Appearance.FaceExpression.NEUTRAL)
	source.free()
	rubber.set_shader_parameter("footprints",footprints)

func folded_suit_pose(source_clip: Animation, donor: Skeleton3D) -> Animation:
	var folded: Animation = source_clip.duplicate()
	# Match the donor's shoulder spacing without scaling the sleeves or hands.
	for side in ["Left","Right"]:
		var shoulder: String = side+"Arm"
		var track := folded.add_track(Animation.TYPE_POSITION_3D)
		folded.track_set_path(track,NodePath("Scene/Root/Skeleton3D:"+shoulder))
		folded.position_track_insert_key(track,0.0,donor.get_bone_rest(donor.find_bone(shoulder)).origin)
	# Bend the wrists toward the chest, with the left forearm crossing in front.
	# Local rotation vectors in degrees preserve the idle motion on every key.
	var offsets := {
		"LeftArm": Vector3(7,0,-3), "LeftForeArm": Vector3(0,0,-10), "LeftHand": Vector3(38,0,31),
		"RightArm": Vector3(1,0,10), "RightForeArm": Vector3(-16,0,-12), "RightHand": Vector3(-37,0,-27),
	}
	for joint in offsets:
		var offset: Vector3 = offsets[joint]
		rotate_pose(folded,joint,offset,offset.length())
	return folded

func rotate_pose(clip: Animation, joint: String, axis: Vector3, degrees: float) -> void:
	var track := clip.find_track(NodePath("Scene/Root/Skeleton3D:"+joint),Animation.TYPE_ROTATION_3D)
	var rotation := Quaternion(axis.normalized(),deg_to_rad(degrees))
	for key in clip.track_get_key_count(track):
		clip.track_set_key_value(track,key,clip.track_get_key_value(track,key)*rotation)

func pose_athlete(animator: AnimationPlayer, rig: Skeleton3D, clip: Animation, footprints: PackedVector4Array, folded := false, bare_skin: Skin = null) -> void:
	preload("res://scripts/character_animations.gd").relax_fingers(clip,rig,folded)
	clip.loop_mode = Animation.LOOP_LINEAR
	var library := AnimationLibrary.new()
	library.add_animation("pose",clip)
	animator.add_animation_library("menu",library)
	animator.play("menu/pose",0.0)
	animator.advance(clip.length*0.4)
	plant_soles(rig,footprints,bare_skin)

func plant_soles(rig: Skeleton3D, footprints: PackedVector4Array, bare_skin: Skin) -> void:
	rig.force_update_all_bone_transforms()
	for side in ["Left", "Right"]:
		var heel := rig.to_global(rig.get_bone_global_pose(rig.find_bone(side+"Foot")).origin)
		var toe := rig.to_global(rig.get_bone_global_pose(rig.find_bone(side+"Toes")).origin)
		var axis := Vector2(toe.x-heel.x,toe.z-heel.z).normalized()
		var center := Vector2(heel.x,heel.z).lerp(Vector2(toe.x,toe.z),0.46)
		if bare_skin:
			var foot := rig.find_bone(side+"Foot")
			# Transform the middle of the bare sole from the scan's bind space.
			var planted := rig.global_transform * rig.get_bone_global_pose(foot) * bare_skin.get_bind_pose(foot)
			var contact := planted * Vector3(0.40 if side == "Left" else -0.40,0,0.142)
			axis = Vector2(planted.basis.z.x,planted.basis.z.z).normalized()
			center = Vector2(contact.x,contact.z)
		footprints.append(Vector4(center.x,center.y,axis.x,axis.y))
