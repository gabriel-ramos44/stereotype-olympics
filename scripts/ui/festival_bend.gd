extends "res://scripts/ui/festival_stadium.gd"
## Another corner of the title stadium: the straight ahead of the camera, its bend and the curved stand.
const HALF_TRACK := 2.8
const RADIUS := 5.6
const BEND := Vector2(-RADIUS, -3.0)
## The stand keeps its distance: its simple crowd is only meant to be seen out of focus.
const FENCE := RADIUS + HALF_TRACK + 5.0
const STAND_FROM := -4.0
const STAND_TO := 37.6
const ROOF_TO := 13.6
const BAY := 0.8

## Point beside the track. Distance runs along the fence, negative on the straight.
func beside(along: float, radius: float) -> Vector3:
	if along <= 0.0:
		return Vector3(BEND.x+radius,0,BEND.y-along)
	var angle := along/FENCE
	return Vector3(BEND.x+radius*cos(angle),0,BEND.y-radius*sin(angle))

func facing(along: float) -> float:
	return maxf(along,0.0)/FENCE-PI*0.5

func bay(group: Array, along: float, depth: float, height: float, dimensions: Vector3, color: String) -> void:
	piece(group,beside(along,FENCE+depth)+Vector3.UP*height,dimensions,color,facing(along))

# Bays farther from the centre widen with the curve.
func bay_width(along: float, depth: float) -> float:
	return BAY*(1.0+(maxf(depth,0.0)/FENCE if along > 0.0 else 0.0))+0.02

func place_track(lanes: MeshInstance3D) -> void:
	lanes.mesh = ribbon()
	rubber.set_shader_parameter("bend",0.0)

func track() -> void:
	super()
	var field := $Infield.mesh as PlaneMesh
	field.size = Vector2(56,44)
	field.subdivide_width = 79
	field.subdivide_depth = 67
	$Infield.position.z = -8
	var turf := field.material as ShaderMaterial
	turf.set_shader_parameter("oval",Vector3(BEND.x,BEND.y,RADIUS))
	turf.set_shader_parameter("far_shade",Vector2(40,50))

# Same UVs and tangents as the plane it replaces: U runs along the lanes, V across them.
func ribbon() -> ArrayMesh:
	var path: Array[Transform3D] = []
	for z in [17.0,8.0,4.0,1.0,-1.0]:
		path.append(Transform3D(Basis.IDENTITY,Vector3(0,0,z)))
	for i in 49:
		var angle := PI*i/48.0
		path.append(Transform3D(Basis(Vector3.UP,angle),Vector3(BEND.x+RADIUS*cos(angle),0,BEND.y-RADIUS*sin(angle))))
	path.append(Transform3D(Basis(Vector3.UP,PI),Vector3(BEND.x-RADIUS,0,9)))
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in path.size():
		for side in 2:
			builder.set_normal(Vector3.UP)
			builder.set_tangent(Plane(path[i].basis*Vector3.FORWARD,1.0))
			builder.set_uv(Vector2(float(i)/path.size(),side))
			builder.add_vertex(path[i]*Vector3((side*2-1)*HALF_TRACK,0,0))
	for i in path.size()-1:
		for corner in [0,2,1,1,2,3]:
			builder.add_index(i*2+corner)
	var mesh := builder.commit()
	mesh.surface_set_material(0,rubber)
	return mesh

func grandstand() -> void:
	const ROWS := 6
	var bays := int((STAND_TO-STAND_FROM)/BAY)
	for i in bays:
		var along := STAND_FROM+(i+0.5)*BAY
		for row in ROWS:
			var height := 1.25+row*0.35
			var depth := 0.42+row*0.62
			bay(boxes,along,depth,height*0.5,Vector3(bay_width(along,depth+0.3),height,0.65),"b8a599" if row == 0 else "666175")
		bay(boxes,along,0.07,0.77,Vector3(BAY-0.025,0.93,0.09),"d9c1aa" if i%2 else "d2b8a9")
		for level in [0.32,1.23]:
			bay(boxes,along,0.04,level,Vector3(bay_width(along,0.2),0.1,0.22),"fff1da")
		for level in [1.31,1.67]:
			bay(boxes,along,0.0,level,Vector3(bay_width(along,0.1),0.08,0.1),"fff4de")
		bay(boxes,along-BAY*0.5,0.0,1.42,Vector3(0.06,0.52,0.06),"fff4de")
		if i%2 == 0:
			for stripe in 3:
				var drop := 0.12 if stripe == 1 else 0.0
				bay(boxes,along+(stripe-1)*0.252,-0.09,0.98-drop*0.5,Vector3(0.256,1.03+drop,0.05),COLORS[2-stripe])
				# This side faces the sun, unlike the title banners.
				boxes[-1][1] = boxes[-1][1].darkened(0.2)
		if along < ROOF_TO:
			roof(i,along)
	for row in ROWS:
		var depth := 0.42+row*0.62
		var spacing := 0.42*FENCE/(FENCE+depth)
		for i in int((STAND_TO-STAND_FROM)/spacing):
			spectator(STAND_FROM+(i+0.5)*spacing,depth,1.25+row*0.35,row,i)

func spectator(along: float, depth: float, height: float, row: int, seat: int) -> void:
	var tall := random.randf_range(0.32,0.54)
	var shade := 0.28 if along < ROOF_TO and row > 1 else 0.0
	bay(rounds,along,depth,height+0.11,Vector3(0.385,tall,0.36),["bd6556","cd9452","418681","ced6cb","435074"][random.randi_range(0,4)])
	rounds[-1][1] = rounds[-1][1].darkened(shade)
	bay(rounds,along,depth,height+tall*0.65,Vector3.ONE*0.26,"e9ae7c" if seat%3 else "8a5448")
	rounds[-1][1] = rounds[-1][1].darkened(shade)

func roof(index: int, along: float) -> void:
	if index%3 == 0:
		bay(boxes,along,2.57,3.18,Vector3(0.19,2.46,0.22),"e8ccb0")
		bay(boxes,along,2.46,4.13,Vector3(0.33,0.33,0.63),"bf8660")
	bay(boxes,along,2.43,4.31,Vector3(0.08,0.18,4.33),"df9840")
	for beam in 4:
		var depth := 0.64+beam*1.17
		bay(boxes,along,depth,4.21,Vector3(bay_width(along,depth),0.11,0.09),"c18239")
	# Radial strips keep the curved roof closed without overlapping faces.
	for strip in 4:
		var depth := 0.745+strip*1.15
		bay(boxes,along,depth,4.45,Vector3(bay_width(along,depth+0.6),0.18,1.15),"ffc651")
		bay(boxes,along,depth,4.57,Vector3(bay_width(along,depth+0.6),0.10,1.17),"fff5e6")

# The string of flags belongs to the title framing.
func bunting() -> void:
	pass

func landscape() -> void:
	const TREE = preload("res://assets/environment/stadium_tree.res")
	const BUSH = preload("res://assets/environment/stadium_bush.res")
	var plants := []
	# Two staggered rows close the gap between the stand and the sky.
	for row in 2:
		for i in 30:
			var along := STAND_FROM+i*1.6+row*0.8
			plant(plants,TREE,beside(along,FENCE+5.2+row*1.5+random.randf_range(0.0,0.8))-Vector3.UP*0.3,random.randf_range(4.6,5.9)+row*0.5,"f6fddd" if (i+row)%2 else "c8f3f5")
	batch(plants,QuadMesh.new(),TREE)
	# Close spacing hides the straight base of each card along the curve.
	for i in 300:
		var along := STAND_FROM+i*0.15
		var height := random.randf_range(0.46,0.78)
		plant(plants,BUSH,beside(along,FENCE-random.randf_range(0.2,0.42))-Vector3.UP*height*0.32,height,["d3edac","bfe0a0","e2f2b4","c9e8b0"][random.randi_range(0,3)])
		# Follow the bend halfway to keep facing the camera. Half of the cards show their back, mirrored.
		var turn := facing(along)*0.5+random.randf_range(-0.5,0.5)+PI*random.randi_range(0,1)
		plants[-1][0].basis = Basis(Vector3.UP,turn)*Basis(Vector3.BACK,random.randf_range(-0.22,0.22))*plants[-1][0].basis
	batch(plants,QuadMesh.new(),BUSH)
	for center in [Vector3(-9.0,8.6,-24),Vector3(3.2,8.0,-26)]:
		var scale_factor := 1.0 if center.x < -5 else 0.6
		for i in 7:
			var h: float = [0.56,1.04,1.40,1.18,0.83,1.06,0.55][i]
			piece(rounds,center+Vector3(i*0.42,h*0.32,0)*scale_factor,Vector3(1.14,h,1.0)*scale_factor,"fffafa")
