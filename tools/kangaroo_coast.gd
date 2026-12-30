extends RefCounted
## Baked first coastal art pass. All nodes created here are presentation only.
const SEA_LEVEL := -9.6
static var erosion_noise := FastNoiseLite.new()
var root: Node3D
var stone: Material
var wood: Material
var cube := BoxMesh.new()
var pebble := CylinderMesh.new()
var canopy := SphereMesh.new()
var grass_mesh: ArrayMesh
var grass_material: StandardMaterial3D
var foliage: StandardMaterial3D
var bark: StandardMaterial3D
var coastal_noise: Texture2D
var crowns: Array[Vector3] = []

static func shore_x(z: float) -> float:
	return -23 + 6*sin(z*.038) + 2.5*sin(z*.11) + 60*exp(-pow((z+165)/45,2))

static func cliff_setback(z: float) -> float:
	return 32.0-15*exp(-pow((z+145)/16,2))+12*exp(-pow((z+122)/8,2))+5*sin(z*.057)+2.3*sin(z*.18)

static func ground_height(x: float, z: float) -> float:
	var inland := shore_x(z)-x
	var face := inland-cliff_setback(z)
	var beach := minf(SEA_LEVEL+inland*.095,-6.5)
	var shelf_width := 4.0+10.0*pow(.5+.5*sin(z*.064+.7),3)
	var shelf := smoothstep(-shelf_width-2,-shelf_width+1,face)
	var height := 17.0+5*sin(z*.031)+2.8*sin(z*.084)
	var face_width := 3.2+4.3*pow(.5+.5*sin(z*.093),3)
	var cut := face+sin(z*.8)*.65+sin(z*.33)*.72
	var crest := .34*smoothstep(-2.4,.7,cut)+.44*smoothstep(.85,face_width*.79,cut)+.22*smoothstep(face_width*.83,face_width+1.6,cut)
	# An oblique escarpment has a short seaward face and a longer inland slope.
	# Its broken rim forms several shoulders with a deep saddle between them.
	var rim := 33.0+8*sin(z*.035)+4*sin(z*.11)
	var shoulder := clampf(1.0-absf(face-rim)/(13.0 if face < rim else 42.0),0,1)
	var saddle := clampf(absf(z+105.0)/25.0,0,1)
	var relief := (10.0+5*sin(z*.051)+3*sin(z*.137))*lerpf(.24,1.0,saddle)
	var ridge := shoulder*relief
	var back_rim := 95.0+16*sin(z*.023)
	ridge += maxf(0,1.0-absf(face-back_rim)/48.0)*(12+7*sin(z*.032+.8))
	var weathering := erosion_noise.get_noise_2d(x*5,z*5)*2.8
	var gully := pow(maxf(0,erosion_noise.get_noise_2d(x*1.4,z*3.0)),2)*13.0
	return beach+shelf*(2.6+sin(z*.082))+height*crest+ridge+(weathering-gully)*smoothstep(5,14,face)

static func color(hex: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.roughness = .95
	return mat

func mesh(label: String, resource: Mesh, position: Vector3, scale: Vector3, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = resource
	node.position = position
	node.scale = scale
	node.material_override = material
	(root if parent == null else parent).add_child(node)
	return node

func build(points: Array[Vector3], rock_material: Material, timber_material: Material, course: Node3D) -> Node3D:
	root = Node3D.new()
	root.name = "AustralianCoast"
	stone = rock_material
	wood = timber_material
	pebble.top_radius = .66
	pebble.bottom_radius = .9
	pebble.radial_segments = 7
	pebble.rings = 1
	canopy.radial_segments = 8
	canopy.rings = 4
	grass_material = color("43522c")
	foliage = color("1b2913")
	bark = color("71624c")
	grass_mesh = tuft()
	coastal_noise = baked_water_noise()
	crowns.clear()
	build_terrain()
	var ocean := PlaneMesh.new()
	ocean.size = Vector2(4000,4000)
	ocean.subdivide_width = 160
	ocean.subdivide_depth = 160
	# Concentrate wave vertices near the course while retaining a distant horizon.
	var ocean_arrays := ocean.get_mesh_arrays()
	var ocean_vertices: PackedVector3Array = ocean_arrays[Mesh.ARRAY_VERTEX]
	for index in ocean_vertices.size():
		for axis in [0,2]:
			var coordinate := ocean_vertices[index][axis]/2000.0
			ocean_vertices[index][axis] = signf(coordinate)*pow(absf(coordinate),2.5)*2000.0
	ocean_arrays[Mesh.ARRAY_VERTEX] = ocean_vertices
	var water_mesh := ArrayMesh.new()
	water_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ocean_arrays)
	var water := ShaderMaterial.new()
	water.shader = preload("res://scenes/minigames/kangaroo/maps/coast/ocean.gdshader")
	water.set_shader_parameter("water_noise",coastal_noise)
	mesh("Ocean", water_mesh, Vector3(0,SEA_LEVEL,-50), Vector3.ONE, water)
	# Sea stacks frame the open-water side and the distant headland, away from the route.
	var stacks := [Vector3(122,23,-93), Vector3(137,16,-115), Vector3(110,12,-151), Vector3(81,28,-160), Vector3(60,19,-179), Vector3(112,10,-29), Vector3(148,25,-46), Vector3(133,13,29)]
	for index in stacks.size():
		var p: Vector3 = stacks[index]
		rock_stack(Vector3(p.x,SEA_LEVEL-1,p.z), Vector3(6+index%3*2,p.y,5+index%2*3), index)
	var rng := RandomNumberGenerator.new()
	rng.seed = 14122026
	build_headlands()
	var assets := preload("res://tools/kangaroo_coast_assets.gd").new()
	var rock_finish := color("9b876e")
	for pile in 23:
		var center_z := rng.randf_range(-218,104)
		for fragment in rng.randi_range(4,10):
			var spread := rng.randf()
			var z := center_z+rng.randf_range(-5,5)*(.5+spread)
			var x := shore_x(z)-cliff_setback(z)+1.8+spread*spread*12
			var size := lerpf(6.0,1.0,spread)*rng.randf_range(.7,1.2)
			var base := Vector3(x,ground_height(x,z)-size*.25,z)
			if clearance(base,points) >= 16:
				assets.scatter("Rock_Medium_%d" % (1+fragment%3),base,Vector3(size*1.4,size,size*.92),rng.randf_range(0,TAU),rock_finish)
	for cluster in 58:
		var center_z := rng.randf_range(-216,108)
		var dune := cluster%4 == 0
		var offset := rng.randf_range(7,22)
		for plant in rng.randi_range(4,9):
			var z := center_z+rng.randf_range(-6,6)
			var inland := offset if dune else cliff_setback(z)+offset
			var x := shore_x(z)-inland+rng.randf_range(-2,2)
			var y := ground_height(x,z)
			if absf(ground_height(x+1,z)-y) > .42 or absf(ground_height(x,z+1)-y) > .42:
				continue
			var base := Vector3(x,y-.08,z)
			if clearance(base,points) < 16:
				continue
			var shrub := not dune and plant%3 != 2
			var label := "Bush_Common" if shrub else ("Grass_Wispy_Tall" if plant%2 == 0 else "Grass_Common_Short")
			var size := rng.randf_range(3.4,6.8) if shrub else rng.randf_range(1,2)
			assets.scatter(label,base,Vector3(size*1.3,size*.65,size),rng.randf_range(0,TAU),foliage if shrub else null)
	var heath := color("41472b")
	var sage := color("52604a")
	for thicket in 44:
		var center_z := rng.randf_range(-292,178)
		var rim := 33.0+8*sin(center_z*.035)+4*sin(center_z*.11)
		var depth := rim+rng.randf_range(-5,15)
		var finish := heath if rng.randf() < .65 else sage
		for plant in rng.randi_range(3,8):
			var z := center_z+rng.randf_range(-8,8)
			var x := shore_x(z)-cliff_setback(z)-depth+rng.randf_range(-3,3)
			var base := Vector3(x,ground_height(x,z)-.45,z)
			var width := rng.randf_range(2.5,5.8)
			assets.scatter("Bush_Common",base,Vector3(width,width*.55,width*1.5),rng.randf_range(-.5,.5),finish)
	# Overlapping rock beds emerge halfway up the exposed face. Leave gaps
	# between beds; coastal scrub grows on their shoulders and lower shelves.
	var limestone := color("957250")
	var weathered := color("816447")
	for center_z: float in [-41,-54,-73,-89,-103,-127,-146,-161,-183]:
		var span := rng.randf_range(9,18)
		var bedding := rng.randf_range(.28,.68)
		for index in rng.randi_range(7,12):
			var z := center_z+rng.randf_range(-span,span)
			var foot := shore_x(z)-cliff_setback(z)
			var face_width := 3.2+4.3*pow(.5+.5*sin(z*.093),3)
			var x := foot-face_width*(bedding+.13*sin(z*.31))
			var width := rng.randf_range(5,10)
			var base := Vector3(x-.8,minf(ground_height(x,z)-width*.54,ground_height(foot+1.,z)-.6),z)
			if clearance(base,points) < 18:
				continue
			assets.scatter("Rock_Medium_%d" % (1+index%3),base,Vector3(width*1.16,width*1.38,width*1.65),rng.randf_range(-.35,.35),weathered if index%4 == 0 else limestone)
			var ledge_x := foot+rng.randf_range(.6,3.8) if index%3 == 0 else foot-face_width-rng.randf_range(0,2.8)
			var ledge := Vector3(ledge_x,ground_height(ledge_x,z)-.25,z)
			if clearance(ledge,points) >= 18:
				var spread := rng.randf_range(2.8,5.6)
				assets.scatter("Bush_Common",ledge,Vector3(spread,spread*.64,spread*1.4),rng.randf_range(-.8,.8),heath if index%3 else sage)
	# Scrub follows sheltered hollows across the hills, with exposed rock in gaps.
	for patch in 110:
		var z := rng.randf_range(-230,95)
		var x := shore_x(z)-cliff_setback(z)-rng.randf_range(9,85)
		if erosion_noise.get_noise_2d(x*3,z*3) < -.12:
			continue
		var base := Vector3(x,ground_height(x,z)-.35,z)
		if clearance(base,points) < 18:
			continue
		var size := rng.randf_range(3.8,7.2)
		assets.scatter("Bush_Common",base,Vector3(size*1.3,size*.48,size),rng.randf_range(0,TAU),sage if patch%3 == 0 else heath)
		if patch%4 == 0:
			var rock := base+Vector3(2,-1,1)
			rock.y = ground_height(rock.x,rock.z)-2.1
			assets.scatter("Rock_Medium_%d" % (1+patch%3),rock,Vector3(4,3,5),rng.randf_range(0,TAU),weathered)
	plant_dunes(assets,points)
	assets.save_to(root)
	water.set_shader_parameter("waterline",baked_foam_mask(course))
	for animal in [
		["Shark","res://assets/sea-animals/Shark.glb",Vector3(44,SEA_LEVEL-.5,8),Vector2(12,18),1.45,1.7,1.2],
		["Crocodile","res://assets/PSX_Crocodile/SaltwaterCrocodile.glb",Vector3(-13,SEA_LEVEL-.28,-15),Vector2(4,8),.45,.5,.85]
	]:
		var swimmer := Node3D.new()
		swimmer.set_script(preload("res://scripts/minigames/kangaroo/coastal_swimmer.gd"))
		swimmer.name = animal[0]
		swimmer.center = animal[2]
		swimmer.radius = animal[3]
		swimmer.phase = animal[5]
		swimmer.speed = animal[6]
		if animal[0] == "Crocodile":
			swimmer.model_yaw = PI
			swimmer.body_sway = .008
			swimmer.body_roll = .008
		swimmer.model_scene = load(animal[1])
		swimmer.model_scale = animal[4]
		root.add_child(swimmer)
	return root

func baked_foam_mask(course: Node3D) -> ImageTexture:
	var image := Image.create(1024,1024,false,Image.FORMAT_R8)
	trace_waterline(course,Transform3D.IDENTITY,image)
	trace_waterline(root,Transform3D.IDENTITY,image)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func trace_waterline(node: Node3D, parent_transform: Transform3D, image: Image) -> void:
	var world := parent_transform * node.transform
	if node.name == "BeachAndCliffs": return
	if node is MeshInstance3D and node.name != "Ocean" and node.mesh != null:
		var bounds: AABB = world * node.mesh.get_aabb()
		if bounds.position.y <= SEA_LEVEL and bounds.end.y >= SEA_LEVEL:
			var faces: PackedVector3Array = node.mesh.get_faces()
			for index in range(0,faces.size(),3):
				var triangle := [world*faces[index],world*faces[index+1],world*faces[index+2]]
				var crossings: Array[Vector3] = []
				for edge in 3:
					var a: Vector3 = triangle[edge]
					var b: Vector3 = triangle[(edge+1)%3]
					if (a.y <= SEA_LEVEL and b.y > SEA_LEVEL) or (b.y <= SEA_LEVEL and a.y > SEA_LEVEL):
						crossings.append(a.lerp(b,(SEA_LEVEL-a.y)/(b.y-a.y)))
				if crossings.size() == 2:
					stamp_waterline(image,Vector2(crossings[0].x,crossings[0].z),Vector2(crossings[1].x,crossings[1].z))
	for child in node.get_children():
		if child is Node3D:
			trace_waterline(child,world,image)

func stamp_waterline(image: Image, a: Vector2, b: Vector2) -> void:
	var origin := Vector2(-200,-250)
	var scale := 1024.0/400.0
	var low := ((a.min(b)-Vector2.ONE*1.6-origin)*scale).floor()
	var high := ((a.max(b)+Vector2.ONE*1.6-origin)*scale).ceil()
	for y in range(maxi(0,int(low.y)),mini(1024,int(high.y)+1)):
		for x in range(maxi(0,int(low.x)),mini(1024,int(high.x)+1)):
			var p := origin + Vector2(x+.5,y+.5)/scale
			var distance := p.distance_to(Geometry2D.get_closest_point_to_segment(p,a,b))
			var strength := (1.0-smoothstep(.15,1.6,distance))*.85
			if strength > image.get_pixel(x,y).r:
				image.set_pixel(x,y,Color(strength,0,0))

func baked_water_noise() -> ImageTexture:
	# Bake a seamless value-noise tile once during authorship, shared by all effects.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77341
	var lattice := PackedFloat32Array()
	for index in 1024:
		lattice.append(rng.randf())
	var image := Image.create(128,128,false,Image.FORMAT_RF)
	for y in 128:
		for x in 128:
			var cell := Vector2i(x/4,y/4)
			var f := Vector2(x%4,y%4)/4.0
			f = f*f*(Vector2(3,3)-2*f)
			var a := lerpf(lattice[cell.y*32+cell.x],lattice[cell.y*32+(cell.x+1)%32],f.x)
			var b := lerpf(lattice[((cell.y+1)%32)*32+cell.x],lattice[((cell.y+1)%32)*32+(cell.x+1)%32],f.x)
			image.set_pixel(x,y,Color(lerpf(a,b,f.y),0,0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func clearance(point: Vector3, route: Array[Vector3]) -> float:
	var result := INF
	for index in range(1, route.size()):
		var a := Vector2(route[index-1].x,route[index-1].z)
		var b := Vector2(route[index].x,route[index].z)
		result = minf(result,Geometry2D.get_closest_point_to_segment(Vector2(point.x,point.z),a,b).distance_to(Vector2(point.x,point.z)))
	return result

func build_terrain() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(560,600)
	plane.subdivide_width = 280
	plane.subdivide_depth = 300
	var arrays := plane.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for index in vertices.size():
		var p := vertices[index] + Vector3(0,0,-40)
		vertices[index].y = ground_height(p.x,p.z)
		var dx := ground_height(p.x+.4,p.z)-ground_height(p.x-.4,p.z)
		var dz := ground_height(p.x,p.z+.4)-ground_height(p.x,p.z-.4)
		normals[index] = Vector3(-dx,.8,-dz).normalized()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = null

	# Leave headroom for the sunlit limestone faces in the compatibility renderer.
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scenes/minigames/kangaroo/maps/coast/coastal_ground.gdshader")
	mat.set_shader_parameter("coastal_noise",coastal_noise)

	# Preserve grid samples (including shared border normals) and original triangle
	# winding. Smaller bounds let the camera and shadow cascades cull independently.
	var land := Node3D.new()
	land.name = "BeachAndCliffs"
	land.position.z = -40
	root.add_child(land)
	var cols := plane.subdivide_width+1
	var rows := plane.subdivide_depth+1
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	const TILE := 56
	for row in range(0,rows,TILE):
		for col in range(0,cols,TILE):
			var width := mini(TILE,cols-col)
			var height := mini(TILE,rows-row)
			var pts := PackedVector3Array()
			var ns := PackedVector3Array()
			var faces := PackedInt32Array()
			for y in range(row,row+height+1):
				var first := y*(cols+1)+col
				pts.append_array(vertices.slice(first,first+width+1))
				ns.append_array(normals.slice(first,first+width+1))
				if y==row+height: break
				var start := (y*cols+col)*6
				for k in range(start,start+width*6):
					var relative := indices[k]-row*(cols+1)-col
					@warning_ignore("integer_division")
					faces.append((relative/(cols+1))*(width+1)+relative%(cols+1))
			var tile := []
			tile.resize(Mesh.ARRAY_MAX)
			tile[Mesh.ARRAY_VERTEX] = pts
			tile[Mesh.ARRAY_NORMAL] = ns
			tile[Mesh.ARRAY_INDEX] = faces
			var terrain := ArrayMesh.new()
			terrain.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,tile)
			mesh("Tile%d_%d" % [col,row],terrain,Vector3.ZERO,Vector3.ONE,mat,land)

func build_headlands() -> void:
	var origin := Vector3(54,SEA_LEVEL-1,-121)
	var axis := Vector3(.91,0,.415).normalized()
	rock_stack(origin-axis*14.,Vector3(8,23,7),10)
	rock_stack(origin+axis*14.,Vector3(9,26,8),11)
	# Sweep an uneven stone vault between the two sea stacks.
	var rings: Array[PackedVector3Array] = []
	for i in 25:
		var t := (i-12)/12.
		var ring := PackedVector3Array()
		var underside := 5.+12.*sqrt(maxf(0.,1.-t*t))+.45*sin(i*1.7)
		var crown := 21.+1.6*t+1.3*t*t+.53*cos(i*.8)
		for j in 16:
			var angle := j*TAU/16.
			var height := lerpf(underside,crown,.5+.5*sin(angle))
			var width := (4.4+1.8*t*t+.48*sin(i*.9+j*.4))*cos(angle)
			ring.append(axis*(t*13.)+Vector3.UP*height+axis.cross(Vector3.UP)*width)
		rings.append(ring)
	for i in [5,9,16,19]:
		crowns.append(origin+rings[i][4])
	join_rings("StoneArch",rings,origin,false)
	# Exposed buttresses at the foot of the inland cliff.
	for i in 18:
		if i in [1,4,5,9,12,16]: continue
		var z := -142.+i*9.8+2.1*sin(i*2.14)
		var x := shore_x(z)-cliff_setback(z)-1.2+1.7*sin(i*3.45)
		var height := clampf(ground_height(x-7.,z)-SEA_LEVEL-2.,6.,19.)
		rock_stack(Vector3(x,SEA_LEVEL-1.,z),Vector3(6.+sin(i*3.),height*(.78+.2*cos(i*1.7)),10.+3.*cos(i)),20+i)

func rock_stack(base: Vector3, dimensions: Vector3, index: int) -> void:
	var rings: Array[PackedVector3Array] = []
	var levels := [0.,.105,.16,.21,.32,.34,.47,.50,.62,.67,.78,.81,.91,.96,1.]
	var widths := [1.12,1.,.84,.93,.91,.84,.86,.79,.81,.72,.74,.65,.64,.55,.43]
	for level in levels.size():
		var t: float = levels[level]
		var ring := PackedVector3Array()
		for side in 18:
			var angle := TAU*side/18.
			var radius: float = widths[level]+.11*sin(angle*3.+index)+.07*sin(side*2.7+index+t*3.)
			if index>=20:
				radius += .32*(1.-smoothstep(.28,.82,t))
			radius += .12*sin(t*5.+index)*sin(PI*t)
			var p := Vector3(cos(angle)*dimensions.x*radius,dimensions.y*t,sin(angle)*dimensions.z*radius)
			p.x += sin(t*2.5+index)*dimensions.x*(.09 if index>=20 else .24)
			p.y += (.36*sin(angle*2.+index)+.16*sin(side*2.2))*(.6+t)
			ring.append(p)
		rings.append(ring)
	if dimensions.y>8. and index%4!=1:
		var center := Vector3.ZERO
		for point in rings[-1]: center += point/rings[-1].size()
		crowns.append(base+center)
	join_rings("SeaStack%d" % index,rings,base,true)

func join_rings(label: String,rings: Array[PackedVector3Array],base: Vector3,cap: bool) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var count := rings[0].size()
	for level in rings.size()-1:
		for side in count:
			var next := (side+1)%count
			var a := rings[level]
			var b := rings[level+1]
			for vertex in [a[side],b[next],b[side],a[side],a[next],b[next]]:
				surface.add_vertex(vertex)
	if cap:
		var center := Vector3.ZERO
		for point in rings[-1]: center += point/count
		for side in count:
			for vertex in [center,rings[-1][side],rings[-1][(side+1)%count]]:
				surface.add_vertex(vertex)
	surface.generate_normals()
	surface.index()
	mesh(label,surface.commit(),base,Vector3.ONE,stone)

func tuft() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade in 23:
		var angle := blade * 2.4
		var direction := Vector3(cos(angle),0,sin(angle))
		var side := direction.cross(Vector3.UP)*.06
		var foot := direction*.16
		var tip := foot + direction*.4 + Vector3(.23,.6+(blade%3)*.15,0)
		for vertex in [foot-side,tip,foot+side,foot+side,tip,foot-side]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	return surface.commit()

func sheoak(base: Vector3, size: float, index: int) -> void:
	var trunk := mesh("SheoakTrunk%d" % index,cube,base+Vector3(.5,2.2,0)*size,Vector3(.25,4.4,.28)*size,bark)
	trunk.rotation.z = -.22
	for crown in 7:
		mesh("SheoakCrown%d_%d" % [index,crown],canopy,base+Vector3(.9+crown*.36,3.7+sin(crown*1.7)*.6,cos(crown*2.4)*.85)*size,Vector3(1.7,1.1,1.4)*size,foliage)

# Keep the foreground sand clear. Groves follow the lip of the cliffs,
# with wind-shaped scrub and tussocks in the sheltered pockets below.
func plant_dunes(assets: RefCounted,points: Array[Vector3]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 82636
	var olive := color("65743a")
	var blue_gum := color("49634a")
	var straw := color("b9a347")
	for center in [-176.,-139.,-113.,-87.,-61.,-37.,-16.,13.,48.]:
		for i in rng.randi_range(3,6):
			var z: float = center+rng.randf_range(-8.,8.)
			var inland := cliff_setback(z)+rng.randf_range(7.,15.)
			var x := shore_x(z)-inland
			var base := Vector3(x,ground_height(x,z)-.74,z)
			if clearance(base,points)<20.: continue
			var size := rng.randf_range(7.,13.)
			assets.scatter("TwistedTree_1" if i%2 else "TwistedTree_3",base,Vector3(size*1.26,size*.95,size),rng.randf_range(-.9,.9))
	plant_shelves(assets,points,olive,blue_gum)
	for cluster in 24:
		var center := rng.randf_range(-170.,49.)
		var setback := rng.randf_range(.57,.95)
		for i in 16:
			var z := center+rng.randf_range(-4.8,4.8)
			var x := shore_x(z)-cliff_setback(z)*setback+rng.randf_range(-2.5,2.5)
			var y := ground_height(x,z)
			if absf(ground_height(x+1.,z)-y)>.38: continue
			var base := Vector3(x,y-.09,z)
			if clearance(base,points)<13.: continue
			var yaw := rng.randf_range(0.,TAU)
			if i<4:
				var size := rng.randf_range(1.6,3.9)
				assets.scatter("Bush_Common",base,Vector3(1.19,.96,1.)*size,yaw,olive if i%2 else blue_gum)
			else:
				var size := rng.randf_range(.72,1.72)
				assets.scatter("Grass_Wispy_Tall",base,Vector3(1.,.86,1.)*size,yaw,straw if i%3 else olive)

func plant_shelves(assets: RefCounted, points: Array[Vector3], olive: Material, sage: Material) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 74201
	var ochre := color("a47b53")
	for crown in crowns:
		for i in 6:
			var tip := crown+Vector3(rng.randf_range(-.9,.9),-.28,rng.randf_range(-1.,1.))
			var size := rng.randf_range(1.6,3.3)
			assets.scatter("Bush_Common",tip,Vector3(1.23,.84,1.)*size,rng.randf_range(0,TAU),olive if i%3 else sage)
	# Loose rock fans and low shrubs at the mouths of sheltered gullies.
	for z0 in [-155.,-130.,-102.,-89.,-62.,-48.,-27.,-11.,13.]:
		for i in 22:
			var z: float = z0+rng.randf_range(-6.,6.)
			var spread := rng.randf()
			var x := shore_x(z)-cliff_setback(z)+4.+spread*9.
			var base := Vector3(x,ground_height(x,z),z)
			if clearance(base,points)<16.: continue
			var size := lerpf(3.5,.55,spread)*rng.randf_range(.68,1.35)
			var yaw := rng.randf_range(0.,TAU)
			if i%3==0:
				assets.scatter("Bush_Common",base-Vector3.UP*.18,Vector3(1.18,.87,1.)*size,yaw,sage)
			else:
				assets.scatter("Rock_Medium_%d" % (1+i%3),base-Vector3.UP*size*.28,Vector3(1.1,.94,1.5)*size,yaw,ochre)
