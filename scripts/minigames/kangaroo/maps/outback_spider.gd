extends Path3D
## Decorative patrol owned by the Outback scene.
@export var patrol_points := PackedVector3Array()
@export var walk_speed := .65
const Patrol = preload("res://scripts/minigames/kangaroo/maps/spider_patrol.gd")
const Family = preload("res://scripts/minigames/kangaroo/maps/spider_family.gd")
# Creek rocks, starting line, climb, fork, zigzag and turnaround.
const SITES := [Vector2(-11,-47),Vector2(8.5,-6),Vector2(-5.5,-62),Vector2(46,-84.5),Vector2(101,-87),Vector2(153,-111)]
var site := -1
var family: Family
var spread := 0.
enum Look { BROWN, HAT, JOEY, GIANT, GOLD }
var patrol: Patrol
var replica := false
var looks: Dictionary = {}
var look := -1
var toes: Array[MeshInstance3D] = []
var coat := StandardMaterial3D.new()
var joints: Array[MeshInstance3D] = []
var dark := StandardMaterial3D.new()
var brown := StandardMaterial3D.new()
var accessory: Node3D
var received := false
var stride := 0.
var threat := 0.
var rustle := AudioStreamPlayer3D.new()
var sound_time := 0.
var animal: Node3D
var legs: Array[MeshInstance3D] = []
var body: Node3D
var abdomen_mesh: SphereMesh

func piece(mesh: Mesh, parent: Node3D, position: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.mesh = mesh
	result.material_override = material
	result.position = position
	result.scale = size
	parent.add_child(result)
	return result

func _ready() -> void:
	var rock := preload("res://assets/PolyDesertFree_v 1.1_by_RunemarkStudio/Update 1.1/OBJ/rock05.obj")
	var stone_material := StandardMaterial3D.new()
	stone_material.albedo_color = Color("bd6840")
	var center := Vector3.ZERO
	for point in patrol_points:
		center += point
	center /= patrol_points.size()
	var bounds := rock.get_aabb()
	for offset in [Vector3(-6,0,0),Vector3(1,0,-6),Vector3(6,0,4)]:
		var factor := 3.2 / bounds.size.length()
		var rock_origin: Vector3 = center + offset
		var nearest := INF
		for point in patrol_points:
			var gap: float = Vector2(point.x-rock_origin.x, point.z-rock_origin.z).length_squared()
			if gap < nearest:
				nearest = gap
				rock_origin.y = point.y
		rock_origin.y -= bounds.position.y*factor + .3
		piece(rock,self,rock_origin,Vector3.ONE*factor,stone_material)
	select_site(0)
	animal = Node3D.new()
	add_child(animal)
	body = Node3D.new()
	animal.add_child(body)

	dark.albedo_color = Color("36291f")
	dark.roughness = .9
	brown.rim_enabled = true
	brown.rim = .34
	brown.albedo_color = Color("5e4935")
	var eyes := StandardMaterial3D.new()
	eyes.albedo_color = Color("101310")
	eyes.roughness = .2
	abdomen_mesh = SphereMesh.new()
	abdomen_mesh.radial_segments = 24
	abdomen_mesh.rings = 12
	coat.vertex_color_use_as_albedo = true
	coat.vertex_color_is_srgb = true
	coat.cull_mode = BaseMaterial3D.CULL_DISABLED
	coat.rim_enabled = true
	coat.rim = .48
	coat.roughness = .88
	var cocoa := Color("4c302a")
	var charcoal := Color("30212a")
	var copper := Color("c26d36")
	var velvet := tufted_mesh([-.5,-.43,-.29,0.,.29,.43,.5],[0.,.255,.41,.5,.41,.255,0.],
		[charcoal,charcoal,cocoa,cocoa,Color("653727"),Color("754330"),Color("754330")],24,12)
	piece(velvet,body,Vector3(0,.54,.48),Vector3(1.19,.99,1.33),coat)
	piece(velvet,body,Vector3(0,.47,-.29),Vector3(.97,.77,.95),coat)
	var shine := StandardMaterial3D.new()
	shine.albedo_color = Color("fff3db")
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1,1]:
		piece(abdomen_mesh,body,Vector3(side*.105,.36,-.736),Vector3(.194,.25,.18),dark)
		piece(velvet,body,Vector3(side*.29,.32,-.77),Vector3(.186,.22,.46),coat).rotation.x = -.49
		for eye in 3:
			var eye_center := Vector3(side*(.106+eye*.126),.587-eye*.021,-.728+eye*eye*.037)
			var diameter := .194 if eye==0 else .098
			piece(abdomen_mesh,body,eye_center,Vector3.ONE*diameter,eyes)
			piece(abdomen_mesh,body,eye_center+Vector3(.12,.19,-.431)*diameter,Vector3.ONE*diameter*.21,shine)
	var thigh := tufted_mesh([-.5,-.39,-.14,.24,.29,.47,.5],[.07,.129,.14,.115,.117,.128,.106],
		[charcoal,cocoa,charcoal,charcoal,copper,copper,copper],12,4)
	var shin := tufted_mesh([-.5,-.4,-.32,-.28,.12,.22,.29,.46,.5],[.118,.13,.126,.12,.1,.093,.088,.073,.06],
		[copper,copper,copper,charcoal,cocoa,cocoa,copper,copper,cocoa],12,4)
	var tip := tufted_mesh([-.5,-.28,.24,.47,.5],[.069,.079,.064,.041,0.],
		[cocoa,charcoal,charcoal,charcoal,charcoal],10,3)
	for i in 8:
		legs.append(piece(thigh,animal,Vector3.ZERO,Vector3.ONE,coat))
		legs.append(piece(shin,animal,Vector3.ZERO,Vector3.ONE,coat))
		toes.append(piece(tip,animal,Vector3.ZERO,Vector3.ONE,coat))
		joints.append(piece(abdomen_mesh,animal,Vector3.ZERO,Vector3.ONE*.261,brown))
	rustle.stream = preload("res://assets/kangaroo/audio/sand.wav")
	rustle.volume_db = -12
	rustle.unit_size = 8
	rustle.max_distance = 31
	animal.add_child(rustle)
	animal.position = patrol.position

func roll() -> void:
	var rng := RandomNumberGenerator.new()
	var n := rng.randi_range(0,99)
	set_look(Look.BROWN if n<70 else Look.HAT if n<82 else Look.JOEY if n<90 else Look.GIANT if n<97 else Look.GOLD)

	select_site(rng.randi_range(0,SITES.size()-1))
	set_family(rng.randf()<.05)

func select_site(value: int) -> void:
	site = value
	var center: Vector2 = SITES[site]
	var points := patrol_points.duplicate()
	for i in points.size():
		points[i].x += center.x-SITES[0].x
		points[i].z += center.y-SITES[0].y
		points[i].y = Patrol.bed_height(points[i])
	curve = Curve3D.new()
	for i in points.size():
		var tangent := (points[(i+1)%points.size()]-points[i-1])/6.
		curve.add_point(points[i],-tangent,tangent)
	curve.add_point(points[0],curve.get_point_in(0),curve.get_point_out(0))
	patrol = Patrol.new(self)
	spread = 0.
	received = false
	if animal: animal.position = patrol.position
	if family: family.initialized = false

func set_family(enabled: bool) -> void:
	if enabled == (family != null): return
	if enabled:
		family = Family.new()
		add_child(family)
		family.present(curve,patrol.distance,spread,look==Look.GIANT,0.)
	else:
		family.queue_free()
		family = null

func set_look(value: int) -> void:
	if look == value: return
	look = value
	if accessory: accessory.queue_free()
	accessory = null
	animal.scale = Vector3.ONE*(3. if look==Look.GIANT else 1.16)
	brown.albedo_color = Color("ffb919") if look==Look.GOLD else Color("c26d36")
	dark.albedo_color = Color("a15e13") if look==Look.GOLD else Color("352125")
	coat.albedo_color = Color(2.4,1.85,.54) if look==Look.GOLD else Color.WHITE
	coat.metallic = .55 if look==Look.GOLD else 0.
	coat.roughness = .34 if look==Look.GOLD else .88
	brown.metallic = .62 if look==Look.GOLD else 0.
	brown.roughness = .27 if look==Look.GOLD else .88
	if look == Look.HAT:
		accessory = Node3D.new()
		body.add_child(accessory)
		accessory.position = Vector3(0,.87,-.25)
		accessory.rotation.z = -.15
		var felt := StandardMaterial3D.new()
		felt.albedo_color = Color("cf8d4d")
		var cylinder := CylinderMesh.new()
		cylinder.height = 1.
		cylinder.top_radius = .44
		piece(cylinder,accessory,Vector3.ZERO,Vector3(1.28,.06,1.14),felt)
		piece(cylinder,accessory,Vector3.UP*.16,Vector3(.72,.31,.66),felt)
		piece(cylinder,accessory,Vector3.UP*.09,Vector3(.74,.09,.68),dark)
	elif look == Look.JOEY:
		accessory = Node3D.new()
		body.add_child(accessory)
		accessory.position = Vector3(0,1.,.32)
		var fur := StandardMaterial3D.new()
		fur.albedo_color = Color("e69b56")
		var cream := StandardMaterial3D.new()
		cream.albedo_color = Color("ffdda3")
		piece(abdomen_mesh,accessory,Vector3(0,.21,0),Vector3(.39,.54,.4),fur)
		piece(abdomen_mesh,accessory,Vector3(0,.2,-.1),Vector3(.31,.4,.27),cream)
		piece(abdomen_mesh,accessory,Vector3(0,.54,-.09),Vector3(.48,.43,.45),fur)
		piece(abdomen_mesh,accessory,Vector3(0,.49,-.28),Vector3(.28,.2,.25),cream)
		piece(abdomen_mesh,accessory,Vector3(0,.53,-.395),Vector3(.13,.09,.08),dark)
		for side in [-1,1]:
			var ear := piece(abdomen_mesh,accessory,Vector3(side*.16,.84,-.04),Vector3(.14,.44,.11),fur)
			ear.rotation.z = -side*.39
			piece(abdomen_mesh,ear,Vector3(0,0,-.28),Vector3(.64,.78,.56),brown)
			piece(abdomen_mesh,accessory,Vector3(side*.135,.59,-.265),Vector3.ONE*.076,dark)
			piece(abdomen_mesh,accessory,Vector3(side*.2,.09,0),Vector3(.19,.26,.38),fur)
			piece(abdomen_mesh,accessory,Vector3(side*.17,.28,-.18),Vector3(.095,.12,.23),fur)

func snapshot() -> Array:
	var state := [look,patrol.mode,patrol.target,patrol.position,patrol.yaw,patrol.gait,patrol.raised,site]
	if family: state.append_array([patrol.distance,spread])
	return state

func sync(state: Array) -> void:
	if site != state[7]: select_site(state[7])
	set_look(state[0])
	patrol.mode = state[1]
	patrol.target = state[2]
	patrol.position = state[3]
	patrol.yaw = state[4]
	patrol.gait = state[5]
	patrol.raised = state[6]
	if state.size()>8:
		patrol.distance = state[8]
		spread = state[9]
	set_family(state.size()>8)
	animal.show()

func tick(delta: float, actors: Array[CharacterBody3D], camera: Camera3D, running: bool) -> void:
	if replica: return
	patrol.sample_time += delta
	if running and patrol.sample_time >= Patrol.SAMPLE:
		patrol.sample_time = 0.
		patrol.scan(actors,looks,camera,animal.scale.y*.52)
	patrol.advance(delta,walk_speed)
	if family:
		var alert := patrol.mode in [Patrol.Mode.WARN, Patrol.Mode.DASH, Patrol.Mode.RETURN]
		spread = move_toward(spread,1. if alert else 0.,delta*(2.6 if alert else .85))

func _process(delta: float) -> void:
	if not animal.visible: return
	var weight := 1.-exp(-delta*24.) if replica and received else 1.
	received = true
	animal.position = animal.position.lerp(patrol.position,weight)
	animal.rotation.y = lerp_angle(animal.rotation.y,patrol.yaw,weight)
	stride = lerpf(stride,patrol.gait,weight)
	threat = lerpf(threat,patrol.raised,weight)
	if family: family.present(curve,patrol.distance,spread,look==Look.GIANT,delta)
	sound_time -= delta
	if patrol.mode == Patrol.Mode.DASH and sound_time <= 0. and DisplayServer.get_name() != "headless":
		sound_time = .105
		rustle.pitch_scale = 1.85+.13*sin(stride)
		rustle.play()
	var moving := patrol.mode not in [Patrol.Mode.WATCH,Patrol.Mode.WARN]
	body.rotation.x = threat*.37
	body.position.y = .13*threat+sin(stride*2)*.026
	for leg in 8:
		var side := -1 if leg<4 else 1
		var index := leg%4
		var step: float = stride + index*PI + (PI if side<0 else 0)
		var reach: float = (index-1.5)*.87
		var hip := Vector3(side*.23,.43+threat*.12,(index-1.5)*.15)
		var knee := Vector3(side*(1.07-absf(index-1.5)*.205),.79+sin(step)*.055,reach*.71)
		var foot := Vector3(side*(1.79-absf(index-1.5)*.52),.035,reach)
		if moving:
			foot += Vector3(0,maxf(0,sin(step))*.18,cos(step)*.22)
		if index == 0:
			knee = knee.lerp(Vector3(side*.64,1.09,-.72),threat)
			foot = foot.lerp(Vector3(side*.94,1.56,-1.37),threat)
		joints[leg].position = knee
		place_segment(legs[leg*2],hip,knee)
		var ankle := knee.lerp(foot,.69) + Vector3(side*.079,-.074,0)
		if index == 0:
			ankle.y += threat*.215
		place_segment(legs[leg*2+1],knee,ankle)
		place_segment(toes[leg],ankle,foot)

func place_segment(segment: MeshInstance3D, start: Vector3, end: Vector3) -> void:
	var offset := end-start
	segment.position = (start+end)*.5
	segment.quaternion = Quaternion(Vector3.UP,offset.normalized())
	segment.scale.y = offset.length()

# Build shared tapered segments with short, swept tufts once per scene.
func tufted_mesh(heights: Array, radii: Array, colors: Array, sides: int, density: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = sides*97+density
	for ring in heights.size()-1:
		for i in sides:
			var angle := TAU*i/sides
			var radial := Vector3(cos(angle),0,sin(angle))
			var tangent := Vector3(-radial.z,0,radial.x)
			var a: Vector3 = radial*radii[ring]+Vector3.UP*heights[ring]
			var b: Vector3 = radial*radii[ring+1]+Vector3.UP*heights[ring+1]
			var normal := (b-a).cross(tangent).normalized()
			var before := maxi(0,ring-1)
			var after := mini(heights.size()-1,ring+2)
			var lower: Vector3 = (radial*(heights[ring+1]-heights[before])-Vector3.UP*(radii[ring+1]-radii[before])).normalized()
			var upper: Vector3 = (radial*(heights[after]-heights[ring])-Vector3.UP*(radii[after]-radii[ring])).normalized()
			for corner in [0,2,1,2,3,1]:
				var row: int = ring+corner%2
				var rotation := Basis(Vector3.UP,-TAU/sides if corner>=2 else 0.)
				surface.set_normal(rotation*(lower if row==ring else upper))
				surface.set_color(colors[row])
				surface.add_vertex(rotation*(radial*radii[row]+Vector3.UP*heights[row]))
			for j in density:
				var t := rng.randf()
				var rotation := Basis(Vector3.UP,-rng.randf()*TAU/sides)
				var root := a.lerp(b,t)-normal*.009
				var length := rng.randf_range(.024,.046)
				var width := tangent*length*.31
				var tip := root+(normal+(b-a).normalized()*1.14+tangent*rng.randf_range(-.5,.5))*length
				var tint: Color = colors[ring].lerp(colors[ring+1],t)
				surface.set_normal(rotation*lower.lerp(upper,t).normalized())
				surface.set_color(tint)
				surface.add_vertex(rotation*(root-width))
				surface.add_vertex(rotation*(root+width))
				surface.set_color(tint.lightened(.11))
				surface.add_vertex(rotation*tip)
	return surface.commit()
