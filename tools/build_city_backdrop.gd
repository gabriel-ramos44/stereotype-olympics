# Static background only. Two city layers and one batch of roof details.
extends RefCounted
const Geometry = preload("res://tools/courtyard_mesh.gd")

func rooftop(g: Geometry, width: float, depth: float, index: int, tint: Color) -> void:
	var edge := tint.lightened(.22)
	var shadow := tint.darkened(.52)
	var z := depth*.5
	# Shallow projecting sunshades, parapets and inset vents on the upper storey.
	g.box(Vector3(0,.36,z-.12),Vector3(width,.48,.24),tint)
	g.box(Vector3(0,.65,z-.12),Vector3(width+.08,.11,.32),edge)
	for side in [-1,1]:
		var x: float = side*width*.28
		g.box(Vector3(x,-1.42,z+.09),Vector3(1.14,1.44,.12),shadow)
		g.box(Vector3(x,-.62,z+.19),Vector3(1.54,.16,.48),edge)
		g.box(Vector3(x,-2.19,z+.14),Vector3(1.32,.14,.32),tint.lightened(.09))
		g.box(Vector3(side*(width*.5-.13),-2.2,z+.075),Vector3(.18,4.4,.15),edge)
	if index%3 != 0:
		g.box(Vector3(0,2.51,0),Vector3(width*.55+.25,.19,depth*.6+.25),edge)
		for j in [-1,0,1]:
			g.box(Vector3(j*.65,1.57,depth*.30+.04),Vector3(.35,.62,.09),shadow)
		return
	if index%2 == 0:
		g.drum(Vector3.UP*1.09,.78,1.75,Color("615a56"),12)
		g.drum(Vector3.UP*2.05,.46,.20,Color("72665b"),12,1.73)
		for level in [.54,1.55]:
			g.drum(Vector3.UP*level,.82,.11,Color("8a7b6f"),12)
		return
	# Open sandstone chhatri visible above the lower houses.
	var red := Color("d3875f")
	g.box(Vector3(0,.36,0),Vector3(3.5,.36,3.5),red)
	for x in [-1,1]:
		for k in [-1,1]:
			g.box(Vector3(x*1.27,1.62,k*1.27),Vector3(.31,2.22,.31),tint)
			g.box(Vector3(x*1.27,2.57,k*1.27),Vector3(.59,.35,.59),red)
	g.box(Vector3(0,2.84,0),Vector3(3.96,.22,3.96),edge)
	g.box(Vector3(0,3.04,0),Vector3(3.46,.21,3.46),red)
	for j in 6:
		var a := j*PI/12
		var b := (j+1)*PI/12
		var radius := maxf(.14,1.52*cos(b))
		g.drum(Vector3.UP*(3.14+.74*(sin(a)+sin(b))),radius,1.48*(sin(b)-sin(a)),edge,16,1.52*cos(a)/radius)
	g.drum(Vector3.UP*4.86,.07,.62,red,8,2.8)

func build() -> Node3D:
	var roofs := Geometry.new()
	var skyline := Node3D.new()
	skyline.name = "CityBackdrop"
	for layer in range(2):
		var transforms: Array[Transform3D] = []
		var colors: Array[Color] = []
		var count := 22 if layer == 0 else 43
		for i in count:
			var angle := TAU * float(i) / count + (0.07 if layer == 0 else 0.13)
			var radius := (33.0 if layer == 0 else 66.0) + sin(i * 4.7) * (3.0 if layer == 0 else 7.0)
			var center := Vector3(cos(angle) * radius * 1.12, 0, sin(angle) * radius)
			var width := 4.7 + fposmod(i * 2.31, 4.0)
			var depth := 5.0 + fposmod(i * 1.73, 3.0)
			var height := (8.2 if layer == 0 else 14.0) + fposmod(i * 5.71, 6.4 if layer == 0 else 9.0)
			var tint := Color("d8ab80").lerp(Color("be815e"), fposmod(i * 0.37, 1)) if layer == 0 else Color("e6b98e").lerp(Color("c49573"), fposmod(i * 0.23, 1))
			if layer == 0 and i % 3 == 0: height -= 1.1
			var facing := Basis(Vector3.UP, -angle - PI / 2)
			add_box(transforms, colors, Transform3D(facing, center + Vector3.UP * height / 2), Vector3(width, height, depth), tint)
			# Flat cornice and recessed rooftop room give a stepped urban silhouette.
			add_box(transforms, colors, Transform3D(facing, center + Vector3.UP * (height + 0.1)), Vector3(width + 0.22, 0.25, depth + 0.22), tint.lightened(0.08))
			if i % 3 != 0:
				add_box(transforms, colors, Transform3D(facing, center + Vector3.UP * (height + 1.3)), Vector3(width * 0.55, 2.4, depth * 0.6), tint)
			if layer == 1:
				# Only the top storeys are visible above the nearer terraces.
				roofs.frame = Transform3D(facing,center+Vector3.UP*height)
				for level in 2:
					for column in [-1,0,1]:
						roofs.box(Vector3(column*width*.31,-1.6-level*3.0,depth*.5+.04),Vector3(.91,1.32,.12),tint.darkened(.46))
				if i % 3 != 0:
					roofs.box(Vector3(0,2.5,0),Vector3(width*.55+.26,.18,depth*.6+.26),tint.lightened(.14))
				else:
					roofs.drum(Vector3.UP*1.05,.88,1.9,Color("796155"),10)
			else:
				roofs.frame = Transform3D(facing,center+Vector3.UP*height)
				rooftop(roofs,width,depth,i,tint)
				for floor_index in range(1, int((height-1.42) / 2.6)+1):
					var sill := height-1.42-floor_index*2.6
					add_box(transforms, colors, Transform3D(facing, center + facing * Vector3(0, sill - 0.76, depth / 2 + 0.04)), Vector3(width, 0.12, 0.14), tint.lightened(0.07))
					for x in [-width * 0.28, width * 0.28]:
						var local := Vector3(x, sill, depth / 2 + 0.015)
						add_box(transforms, colors, Transform3D(facing, center + facing * local), Vector3(0.85, 1.15, 0.04), Color("755248"))
		var batch := MeshInstance3D.new()
		batch.name = "NearbyBlocks" if layer == 0 else "DistantSilhouettes"
		var cube := BoxMesh.new()
		cube.size = Vector3.ONE
		var arrays := cube.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in transforms.size():
			var normal_basis := transforms[i].basis.inverse().transposed()
			for vertex in indices:
				builder.set_color(colors[i])
				builder.set_normal((normal_basis * normals[vertex]).normalized())
				builder.add_vertex(transforms[i] * vertices[vertex])
		builder.index()
		batch.mesh = builder.commit()
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.roughness = 1.0
		batch.material_override = material
		skyline.add_child(batch)
	var crown := MeshInstance3D.new()
	crown.name = "Rooflines"
	crown.mesh = roofs.mesh()
	crown.material_override = skyline.get_node("NearbyBlocks").material_override
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skyline.add_child(crown)
	return skyline
func add_box(transforms: Array[Transform3D], colors: Array[Color], at: Transform3D, size: Vector3, tint: Color) -> void:
	transforms.append(Transform3D(at.basis.scaled_local(size), at.origin))
	colors.append(tint)
