extends RefCounted
## Baked scenery. Geometry is visual only and stays outside the jumping corridor.

static func material(color: String) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = Color(color)
	result.roughness = 1.0
	return result

static func mesh_node(parent: Node3D, mesh: Mesh, position: Vector3, scale: Vector3, tint: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = tint
	instance.position = position
	instance.scale = scale
	parent.add_child(instance)
	return instance

static func bed_height(x: float, z: float) -> float:
	return -8.8 + 1.0 * sin(x*.095 + sin(z*.08)) + .72*cos(z*.12+x*.036) + .25*sin(x*.34-z*.23)

# Broad, broken ridgelines rise from the same surface as the creek bed.
static func ridge_height(x: float, z: float, distance_to_course: float) -> float:
	var bend := z + .22*x + 8*sin(x*.047)
	var north := exp(-pow((bend+157)/19, 2)) * (19+7*sin(x*.06)+4*cos(x*.12))
	var west := exp(-pow((x+61+6*sin(z*.065))/17, 2)) * (12+6*cos(z*.08))
	var east := exp(-pow((bend-32)/22, 2)) * (10+5*sin(x*.078))
	var massif := north + west + east
	var crest := minf(massif, 13 + 3*sin(x*.053-z*.037))
	var gullies := absf(sin(x*.22+sin(z*.14))) * cos(z*.23+x*.09)
	return (crest + smoothstep(2,9,crest)*(1.45*gullies + .6*sin(crest*1.25))) * smoothstep(19,42,distance_to_course)

static func build(points: Array[Vector3]) -> Node3D:
	var scenery := Node3D.new()
	scenery.name = "Outback"
	var earth := ShaderMaterial.new()
	earth.shader = preload("res://scenes/minigames/kangaroo/maps/outback/earth.gdshader")
	earth.set_shader_parameter("mineral",preload("res://assets/environment/india_wear.res"))
	var strata_gravel := material("925c42")
	
	
	var rng := RandomNumberGenerator.new()
	rng.seed = 210719
	var bounds := AABB(points[0], Vector3.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	var horizon := PlaneMesh.new()
	horizon.size = Vector2(4000,4000)
	var horizon_sand := material("aa7c54")
	mesh_node(scenery,horizon,Vector3(bounds.get_center().x,-11,bounds.get_center().z),Vector3.ONE,horizon_sand)
	var ground := PlaneMesh.new()
	ground.size = Vector2(bounds.size.x + 350, bounds.size.z + 350)
	ground.subdivide_width = ceili(ground.size.x / 3)
	ground.subdivide_depth = ceili(ground.size.y / 3)
	var center_xz := Vector3(bounds.get_center().x, 0, bounds.get_center().z)
	var arrays := ground.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors := PackedColorArray()
	for i in vertices.size():
		var point := vertices[i] + center_xz
		var rise := ridge_height(point.x, point.z, clearance(point, points))
		var h := bed_height(point.x, point.z) + rise
		vertices[i].y = h

		var sand := Color("925338").lerp(Color("cb9565"), clampf((h-rise+10.6)/3.8,0,1))
		var groove := smoothstep(.35,.92,cos(point.x*.23+sin(point.z*.15)+point.z*.1)) * (1.0-smoothstep(-9.7,-8.1,h))
		sand = sand.lerp(Color("704434"), groove*.65)
		colors.append(sand.lerp(Color("97654e").lerp(Color("b58262"), .5+.45*sin(h*1.7+sin(point.x*.12))), smoothstep(1,10,rise)))
	var stride := ground.subdivide_width + 2
	for i in vertices.size():
		var column := i % stride
		var dx := vertices[i+1 if column < stride-1 else i] - vertices[i-1 if column > 0 else i]
		var dz := vertices[i+stride if i+stride < vertices.size() else i] - vertices[i-stride if i>=stride else i]
		normals[i] = dz.cross(dx).normalized()
		if normals[i].y < 0:
			normals[i] = -normals[i]
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var batching := preload("res://tools/outback_batches.gd")
	batching.ground_tiles(scenery,ground,arrays,center_xz,earth)
	var stones: Array[MeshInstance3D] = []
	var landscape := preload("res://tools/outback_landscape.gd")
	var canopy := ShaderMaterial.new()
	canopy.shader = preload("res://scenes/minigames/kangaroo/maps/outback/gum.gdshader")
	canopy.set_shader_parameter("mineral",preload("res://assets/environment/india_wear.res"))
	var boulders: Array[Mesh] = [landscape.new().boulder(17),landscape.new().boulder(53),landscape.new().boulder(92)]
	for index in range(1, points.size() - 1, 2):
		var tangent := (points[index + 1] - points[index - 1]).normalized()
		var bank := Vector3(tangent.z, 0, -tangent.x) * (1 if index % 4 == 1 else -1)
		for cluster in 3:
			var location := points[index] + bank * rng.randf_range(7, 14)
			location += tangent*(cluster-1)*1.77
			var model := boulders[rng.randi_range(0, boulders.size() - 1)]
			var box := model.get_aabb()
			var factor := rng.randf_range(3, 7) / box.size.length()
			location.y = bed_height(location.x, location.z) - box.position.y * factor - .2
			var boulder := mesh_node(scenery, model, location, Vector3.ONE * factor, canopy)
			stones.append(boulder)
			boulder.rotation.y = rng.randf_range(0, TAU)
			for pebble in 6:
				var spot := location + Vector3(rng.randf_range(-2.6,2.6),0,rng.randf_range(-2.6,2.6))
				var pebble_scale := rng.randf_range(.22,.75) / box.size.length()
				spot.y = bed_height(spot.x,spot.z) - box.position.y * pebble_scale
				var small := mesh_node(scenery, model, spot, Vector3.ONE * pebble_scale, strata_gravel)
				small.rotation.y = rng.randf()*TAU
				stones.append(small)
	batching.group(scenery,stones,32.)
	var finish := material("ffffff")
	finish.vertex_color_use_as_albedo = true
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gums := [landscape.new().gum(79),landscape.new().gum(422),landscape.new().gum(91)]
	var tuft := landscape.new().spinifex()
	# These opaque, static meshes have no vertex displacement or alpha cutouts.
	for plant: ArrayMesh in gums+[tuft]:
		var depth := SurfaceTool.new()
		depth.begin(Mesh.PRIMITIVE_TRIANGLES)
		var data := plant.surface_get_arrays(0)
		var positions: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for id in data[Mesh.ARRAY_INDEX]:
			depth.add_vertex(positions[id])
		depth.index()
		plant.shadow_mesh = depth.commit()
	var banks := {}
	var sandstone := ShaderMaterial.new()
	sandstone.shader = preload("res://scenes/minigames/kangaroo/maps/outback/escarpment.gdshader")
	sandstone.set_shader_parameter("mineral",preload("res://assets/environment/india_wear.res"))
	var cliffs := [landscape.new().mesa(139),landscape.new().mesa(54)]
	for i in 19:
		var angle := i*TAU/19+.07
		var at := center_xz+Vector3.RIGHT.rotated(Vector3.UP,angle)*(280+24*sin(i*7.1))
		at.y = -13
		var distant := mesh_node(scenery,cliffs[i%2],at,Vector3(31+12*cos(i*2.8),27+10*sin(i*5.2),32),sandstone)
		distant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 17:
		var angle := i*TAU/17+.18
		var at := center_xz+Vector3.RIGHT.rotated(Vector3.UP,angle)*rng.randf_range(153,219)
		at.y = -12
		var scale := Vector3(rng.randf_range(17,40),rng.randf_range(19,36),rng.randf_range(12,24))
		var cliff := mesh_node(scenery,cliffs[i%2],at,scale,sandstone)
		cliff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for index in points.size()-1:
		var dir := (points[index+1]-points[index]).normalized()
		var lateral := Vector3(-dir.z,0,dir.x).normalized()
		for side in [-1,1]:
			var at: Vector3 = points[index]+lateral*side*rng.randf_range(10,29)
			if index == 0:
				at = Vector3(side*13,0,-14)
			if clearance(at,points)<8:
				continue
			at.y = bed_height(at.x,at.z)+ridge_height(at.x,at.z,clearance(at,points))-.46
			if index == 0 or rng.randf()<.42:
				var height := 1.31 if index==0 else rng.randf_range(.73,1.35)
				var tree := mesh_node(scenery,gums[rng.randi()%3],at,Vector3.ONE*height,canopy)
				tree.rotation.y = rng.randf()*TAU
			for j in 13:
				var pos := at+Vector3(rng.randf_range(-6,6),0,rng.randf_range(-6,6))
				pos.y = bed_height(pos.x,pos.z)+ridge_height(pos.x,pos.z,clearance(pos,points))
				var scale := rng.randf_range(.42,1.44)
				var cell := Vector2i(floori(pos.x/28.),floori(pos.z/28.))
				if not banks.has(cell):
					banks[cell] = []
				banks[cell].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale),pos))
	for transforms: Array in banks.values():
		var batch := MultiMeshInstance3D.new()
		var plants := MultiMesh.new()
		plants.transform_format = MultiMesh.TRANSFORM_3D
		plants.mesh = tuft
		plants.instance_count = transforms.size()
		for i in transforms.size():
			plants.set_instance_transform(i,transforms[i])
		batch.multimesh = plants
		batch.material_override = finish
		scenery.add_child(batch)
	return scenery

static func clearance(position: Vector3, points: Array[Vector3]) -> float:
	var distance := INF
	for point in points:
		distance = minf(distance, Vector2(position.x - point.x, position.z - point.z).length())
	return distance
