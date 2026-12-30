extends Node3D
## Followers sample the same trail as their mother, even while she turns to face a player.
const Trail = preload("res://scripts/minigames/kangaroo/maps/spider_patrol.gd")
const OFFSETS := [Vector2(-.57,2.2),Vector2(.56,2.83),Vector2(-.15,3.85)]
var young: Array[Node3D] = []
var trail_distance := 0.
var spread := 0.
var initialized := false

func _init() -> void:
	var ball := SphereMesh.new()
	ball.radial_segments = 12
	ball.rings = 6
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	add_part(shell,ball,Vector3(0,.55,.38),Vector3(1.24,1.1,1.45),Color("84422a"))
	add_part(shell,ball,Vector3(0,.49,-.33),Vector3(1,.86,.96),Color("41242a"))
	for side in [-1,1]:
		add_part(shell,ball,Vector3(side*.15,.61,-.76),Vector3.ONE*.255,Color("151220"))
		add_part(shell,ball,Vector3(side*.15+.035,.66,-.87),Vector3.ONE*.058,Color.WHITE)
	var torso := shell.commit()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = .83
	var groups := [leg_group(ball,0),leg_group(ball,1)]
	for i in OFFSETS.size():
		var child := Node3D.new()
		add_child(child)
		young.append(child)
		child.scale = Vector3.ONE*[.39,.335,.285][i]
		for part in [torso,groups[0],groups[1]]:
			var piece := MeshInstance3D.new()
			piece.mesh = part
			piece.material_override = finish
			child.add_child(piece)

# Two alternating sets of four legs keep each spiderling to three meshes.
func leg_group(ball: Mesh, parity: int) -> ArrayMesh:
	var group := SurfaceTool.new()
	group.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var side := 1 if i%2==parity else -1
		var hip := Vector3(side*.26,.44,(i-1.5)*.19)
		var knee := Vector3(side*(1.13-absf(i-1.5)*.23),.76,(i-1.5)*.61)
		var foot := Vector3(side*(1.8-absf(i-1.5)*.49),.04,(i-1.5)*.91)
		for end in [hip,foot]:
			var axis: Vector3 = end-knee
			add_part(group,ball,(end+knee)*.5,Vector3(.218,axis.length()+.16,.218),Color("39202a"),Basis(Quaternion(Vector3.UP,axis.normalized())))
		add_part(group,ball,knee,Vector3.ONE*.32,Color("db7439"))
	return group.commit()

func add_part(surface: SurfaceTool, mesh: Mesh, center: Vector3, size: Vector3, color: Color, rotation := Basis.IDENTITY) -> void:
	var data := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	surface.set_color(color)
	for index in data[Mesh.ARRAY_INDEX]:
		surface.set_normal(rotation*(normals[index]/size).normalized())
		surface.add_vertex(center+rotation*(points[index]*size))

func present(curve: Curve3D, distance: float, scatter: float, giant: bool, delta: float) -> void:
	var length := curve.get_baked_length()
	var weight := 1.-exp(-delta*18.) if initialized else 1.
	trail_distance = fposmod(trail_distance + wrapf(distance-trail_distance,-length*.5,length*.5)*weight,length)
	spread = lerpf(spread,scatter,weight)
	for i in young.size():
		var child := young[i]
		var offset: Vector2 = OFFSETS[i]
		var t := fposmod(trail_distance-offset.y-(1.9 if giant else 0.),length)
		var point := curve.sample_baked(t)
		var forward := (curve.sample_baked(fposmod(t+.1,length))-point).normalized()
		var lateral := forward.cross(Vector3.UP).normalized()
		point += lateral*(offset.x+.11*sin(t*2.+i))
		point += (lateral*signf(offset.x)*(1.45 if i!=2 else .74)-forward*(1.25 if i==2 else .34))*spread
		point.y = Trail.bed_height(point)
		var motion := point-child.position
		var walking := initialized and motion.length_squared()>.000001
		if walking: forward = motion.normalized()
		child.position = point
		child.rotation.y = lerp_angle(child.rotation.y,atan2(-forward.x,-forward.z),weight)
		var step := sin(t*14.+spread*25.+i)*.14 if walking else 0.
		child.get_child(1).position = Vector3(0,maxf(step,0.),step)
		child.get_child(2).position = Vector3(0,maxf(-step,0.),-step)
	initialized = true
