extends SceneTree
## Bake with --headless --script tools/build_portrait_meshes.gd -- /path/to/blender
## Append --hair-only after the Blender path to leave the shared body alone.
## Coordinates are in the shared character's bind space, before actor scaling.
const BASE = preload("res://assets/reanimated-char/character-medium.glb")
const OUTPUT := "res://assets/characters/portraits/"
var head_bind: Transform3D
var strands: SurfaceTool
var vertex_count := 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var model := BASE.instantiate()
	var body: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false)[0]
	var head := -1
	for i in body.skin.get_bind_count():
		if body.skin.get_bind_name(i) == &"Head":
			head = i
			head_bind = body.skin.get_bind_pose(i)
	assert(head >= 0)
	var args := OS.get_cmdline_user_args()
	if args.has("--subway-hands"):
		var data := body.mesh.surface_get_arrays(0)
		if data[Mesh.ARRAY_COLOR] == null:
			var colors := PackedColorArray()
			colors.resize(data[Mesh.ARRAY_VERTEX].size())
			colors.fill(Color.WHITE)
			data[Mesh.ARRAY_COLOR] = colors
		refine_limbs(data,body.skin)
		preload("res://tools/portrait_hands.gd").sculpt(data)
		var commuter := ArrayMesh.new()
		commuter.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		model.free()
		quit(ResourceSaver.save(commuter,"res://assets/characters/subway_body.res",ResourceSaver.FLAG_COMPRESS))
		return
	if args.is_empty():
		push_error("Pass the Blender executable after --")
		model.free()
		quit(1)
		return
	var india := args.has("--india")
	var bush := args.has("--outback")
	if not bush and not india and not args.has("--hair-only") and not bake_body(body, head, args[0]):
		model.free()
		quit(1)
		return
	model.free()
	var subway := args.has("--subway-styles")
	var fiber_map := load(OUTPUT+"fibers.res") as Texture2D if subway or india or bush else bake_fibers()
	if fiber_map == null:
		quit(1)
		return
	var styles := ["curtain","bob"] if subway else ["parted", "swept", "surf","curtain","bob"]
	if india:
		styles = ["crop"]
	if bush:
		styles = ["auburn"]
	for style in styles:
		strands = SurfaceTool.new()
		vertex_count = 0
		strands.begin(Mesh.PRIMITIVE_TRIANGLES)
		sculpt(style)
		var hair := strands.commit()
		hair = bake_crown(hair,style,args[0])
		if hair == null:
			quit(1)
			return
		var material := ShaderMaterial.new()
		material.shader = preload("res://scripts/ui/stadium_hair.gdshader")
		material.set_shader_parameter("fiber_map",fiber_map)
		material.set_shader_parameter("tint", Color({"parted":"312c2e", "swept":"20181b", "surf":"fca440","curtain":"231f21","bob":"30242a","crop":"281c1a","auburn":"913d28"}[style]))
		material.set_shader_parameter("silky", style in ["parted","curtain","bob"])
		hair.surface_set_material(0, material)
		save_mesh(hair, style)
	quit()

func bake_fibers() -> Texture2D:
	# Tileable strand slopes (RG) and pigment variation (B), shared by all cuts.
	var image := Image.create(256,128,false,Image.FORMAT_RGBA8)
	for y in image.get_height():
		var v := TAU*y/image.get_height()
		for x in image.get_width():
			var u := TAU*x/image.get_width()
			var clump := 5.0*u+0.57*sin(v+2.0*u)
			var strand := 16.0*u+1.25*sin(clump)+0.83*sin(v+u)
			var fine := 39.0*u+1.8*sin(strand)+1.2*sin(2.0*v)
			var slope := 0.22*cos(clump)+0.19*cos(strand)+0.105*cos(fine)
			var grain := 0.19*sin(clump)+0.14*sin(strand)+0.10*sin(fine)
			image.set_pixel(x,y,Color(0.5+0.045*sin(v+clump),0.5+0.5*slope,0.5+grain))
	image.generate_mipmaps()
	var path := OUTPUT+"fibers.res"
	if ResourceSaver.save(ImageTexture.create_from_image(image),path,ResourceSaver.FLAG_COMPRESS) != OK:
		return null
	return load(path)

func bake_crown(guides: ArrayMesh, style: String, blender: String) -> ArrayMesh:
	var a := guides.surface_get_arrays(0)
	var rows := []
	var inverse := head_bind.affine_inverse()
	for i in a[Mesh.ARRAY_VERTEX].size():
		var p: Vector3 = inverse * a[Mesh.ARRAY_VERTEX][i] - shape_head(CENTER)
		var uv: Vector2 = a[Mesh.ARRAY_TEX_UV][i]
		var color: Color = a[Mesh.ARRAY_COLOR][i]
		rows.append([p.x,p.y,p.z,uv.x,uv.y,color.r,color.a])
	var file := FileAccess.open("res://.godot/crown-input.json",FileAccess.WRITE)
	file.store_string(JSON.stringify([rows,a[Mesh.ARRAY_INDEX]]))
	file.close()
	var output := []
	var script := ProjectSettings.globalize_path("res://tools/sculpt_crown.py")
	if OS.execute(blender,["-b","--factory-startup","--offline-mode","--python-exit-code","1","--python",script,"--",style],output,true) != 0:
		push_error(str(output))
		return null
	var result = JSON.parse_string(FileAccess.get_file_as_string("res://.godot/crown-output.json"))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in result[0]:
		var n := (head_bind.basis*Vector3(v[3],v[4],v[5])).normalized()
		var t := (head_bind.basis*Vector3(v[6],v[7],v[8])).slide(n).normalized()
		surface.set_normal(n)
		surface.set_tangent(Plane(t,1.0))
		surface.set_uv(Vector2(v[9],v[10]))
		surface.set_color(Color(v[11],v[11],v[11],v[12]))
		surface.add_vertex(head_bind*(shape_head(CENTER)+Vector3(v[0],v[1],v[2])))
	for idx in result[1]:
		surface.add_index(int(idx))
	var mesh := surface.commit()
	print(style," triangles: ",guides.surface_get_array_index_len(0)/3," -> ",mesh.surface_get_array_index_len(0)/3)
	return mesh

func save_mesh(mesh: ArrayMesh, id: String) -> void:
	var error := ResourceSaver.save(mesh, OUTPUT + id + ".res", ResourceSaver.FLAG_COMPRESS)
	assert(error == OK)

func bake_body(body: MeshInstance3D, head: int, blender: String) -> bool:
	var data := body.mesh.surface_get_arrays(0)
	# One pass everywhere avoids cracks at animated joints, two on the face.
	subdivide(data, -1)
	subdivide(data, head)
	round_jaw(data)
	var points := []
	for p in data[Mesh.ARRAY_VERTEX]:
		points.append([p.x,p.y,p.z])
	var file := FileAccess.open("res://.godot/body-input.json", FileAccess.WRITE)
	file.store_string(JSON.stringify([points, data[Mesh.ARRAY_INDEX]]))
	file.close()
	var output := []
	var script := ProjectSettings.globalize_path("res://tools/sculpt_body.py")
	if OS.execute(blender, ["--background","--factory-startup","--offline-mode","--python-exit-code","1","--python",script],output,true) != 0:
		push_error(str(output))
		return false
	var result = JSON.parse_string(FileAccess.get_file_as_string("res://.godot/body-output.json"))
	if not result is Array or result.size() != points.size():
		return false
	for i in result.size():
		var row: Array = result[i]
		if row[6] > 0:
			data[Mesh.ARRAY_VERTEX][i] = Vector3(row[0],row[1],row[2])
			var normal := Vector3(row[3],row[4],row[5])
			data[Mesh.ARRAY_NORMAL][i] = data[Mesh.ARRAY_NORMAL][i].lerp(normal,row[6]).normalized()
	refine_limbs(data,body.skin)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var p := vertices[i]
		if p.y > 2.52:
			vertices[i] = p.lerp(shape_head(p),smoothstep(2.52,2.63,p.y))
		elif absf(p.x) > 1.21:
			var wrist := Vector3(signf(p.x)*1.36,2.275,0.04)
			var scale := Vector3(0.055,0.15,0.15)
			vertices[i] += (p-wrist)*scale*smoothstep(1.21,1.39,absf(p.x))
		elif p.y < 0.42:
			vertices[i] = p.lerp(shape_foot(p),1.0-smoothstep(0.22,0.42,p.y))
	data[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	print("Shared body triangles: ", mesh.surface_get_array_index_len(0)/3)
	return ResourceSaver.save(mesh,"res://assets/characters/body.res",ResourceSaver.FLAG_COMPRESS) == OK

func round_jaw(data: Array) -> void:
	# Blend the lower silhouette towards a round chin, keeping neck and eyes fixed.
	var radii := Vector3(0.435, 0.57, 0.516)
	var center := Vector3(0, 3.18, 0.015)
	for i in data[Mesh.ARRAY_VERTEX].size():
		var p: Vector3 = data[Mesh.ARRAY_VERTEX][i]
		if p.y < 2.59 or p.y > 3.15:
			continue
		var unit := (p - center) / radii
		var weight := smoothstep(0.14,0.34,Vector2(p.x,p.z).length()) * (1.0-smoothstep(2.77,3.15,p.y))
		var target := center + unit.normalized()*radii
		data[Mesh.ARRAY_VERTEX][i] = p.lerp(target, weight*0.84)
		data[Mesh.ARRAY_NORMAL][i] = data[Mesh.ARRAY_NORMAL][i].lerp((unit/radii).normalized(),weight).normalized()

func refine_limbs(data: Array, skin: Skin) -> void:
	# Bind-space height keeps the outsole aligned as the toes bend.
	for i in data[Mesh.ARRAY_VERTEX].size():
		data[Mesh.ARRAY_COLOR][i].a = clampf(data[Mesh.ARRAY_VERTEX][i].y * 4.0, 0.0, 1.0)
	# The mitten uses a common three-joint curl. Keep its base as the palm.
	for side in ["Left", "Right"]:
		var joints := PackedInt32Array()
		for joint in 3:
			for i in skin.get_bind_count():
				if skin.get_bind_name(i) == StringName(side + "HandIndex" + str(joint+1)):
					joints.append(i)
		assert(joints.size() == 3)
		for i in data[Mesh.ARRAY_VERTEX].size():
			var p: Vector3 = data[Mesh.ARRAY_VERTEX][i]
			if not joints.has(data[Mesh.ARRAY_BONES][4*i]) or absf(p.x) < 1.55:
				continue
			var dx := absf(p.x)-1.55
			p.x -= signf(p.x)*dx*0.79
			p.y += dx*0.26
			p.z = lerpf(p.z,0.04,dx*1.4)
			data[Mesh.ARRAY_VERTEX][i] = p
			for k in 4:
				data[Mesh.ARRAY_BONES][4*i+k] = joints[mini(k,1)]
				data[Mesh.ARRAY_WEIGHTS][4*i+k] = [0.55,0.45,0.0,0.0][k]
		for finger in 4:
			add_finger(data, joints, 1.0 if side == "Left" else -1.0, finger)

func add_finger(data: Array, joints: PackedInt32Array, mirror: float, digit: int) -> void:
	const SIDES := 8
	var start: int = data[Mesh.ARRAY_VERTEX].size()
	var length: float = [0.216,0.26,0.276,0.249][digit]
	var radius: float = [0.031,0.035,0.036,0.034][digit]
	for ring in 10:
		var cap := sin(maxi(0,ring-6)*PI/6.0)
		var t := minf(ring/6.0,1.0)*(1.0-radius/length)+cap*radius/length
		var x := 1.535 + t*length
		var center := Vector3(x,2.25-0.065*t-0.022*t*t,0.036+(digit-1.5)*(0.059+0.009*t))
		var curl := smoothstep(1.524,1.603,x) + smoothstep(1.61,1.735,x)
		for j in SIDES:
			var a := TAU*j/SIDES
			var radial := Vector3(0.31*cos(a),cos(a),sin(a))
			var p := center + radial * Vector3(1,1.38,1) * radius * sqrt(1.0-cap*cap)
			var n := (radial*sqrt(1.0-cap*cap)+Vector3(1,-0.35,0)*cap).normalized()
			p.x *= mirror
			n.x *= mirror
			data[Mesh.ARRAY_VERTEX].append(p)
			data[Mesh.ARRAY_NORMAL].append(n)
			var tangent := Vector3(mirror,-0.35,0).slide(n).normalized()
			if cap > 0.99:
				tangent = Vector3.BACK
			data[Mesh.ARRAY_TANGENT].append_array([tangent.x,tangent.y,tangent.z,1.0])
			data[Mesh.ARRAY_COLOR].append(Color.WHITE)
			data[Mesh.ARRAY_TEX_UV].append(Vector2(0.88-t*0.054,0.18+digit*0.017))
			data[Mesh.ARRAY_BONES].append_array([joints[0],joints[1],joints[2],0])
			data[Mesh.ARRAY_WEIGHTS].append_array([maxf(1-curl,0),1-absf(curl-1),maxf(curl-1,0),0.0])
			if ring > 0:
				var base := start+(ring-1)*SIDES
				var u := base+j
				var v := base+(j+1)%SIDES
				if mirror < 0:
					var swap := u
					u = v
					v = swap
				data[Mesh.ARRAY_INDEX].append_array([u,u+SIDES,v,v,u+SIDES,v+SIDES])

func subdivide(data: Array, head: int) -> void:
	var indices := PackedInt32Array()
	var edges := {}
	for i in range(0, data[Mesh.ARRAY_INDEX].size(), 3):
		var tri: PackedInt32Array = data[Mesh.ARRAY_INDEX].slice(i,i+3)
		var rigid := true
		for v in tri:
			if head < 0:
				continue
			if data[Mesh.ARRAY_BONES][4*v] != head or data[Mesh.ARRAY_WEIGHTS][4*v] < 0.999:
				rigid = false
		if not rigid:
			indices.append_array(tri)
			continue
		var a := midpoint(data, edges, tri[0], tri[1])
		var b := midpoint(data, edges, tri[1], tri[2])
		var c := midpoint(data, edges, tri[2], tri[0])
		indices.append_array([tri[0],a,c, a,tri[1],b, c,b,tri[2], a,b,c])
	data[Mesh.ARRAY_INDEX] = indices

func midpoint(data: Array, edges: Dictionary, a: int, b: int) -> int:
	var key := Vector2i(mini(a,b), maxi(a,b))
	if edges.has(key):
		return edges[key]
	var index: int = data[Mesh.ARRAY_VERTEX].size()
	edges[key] = index
	var p: Vector3 = data[Mesh.ARRAY_VERTEX][a]
	var q: Vector3 = data[Mesh.ARRAY_VERTEX][b]
	var na: Vector3 = data[Mesh.ARRAY_NORMAL][a]
	var nb: Vector3 = data[Mesh.ARRAY_NORMAL][b]
	# Cubic Hermite midpoint on the two tangent planes. Keep the neck seam flat.
	var curve := ((q-p).slide(na) - (q-p).slide(nb)) * 0.125
	# Blender rounds the torso and limbs on a welded proxy. Split normals at
	# UV seams must not move their shared midpoint before welding.
	var point := (p+q)*0.5 + curve * smoothstep(2.7,2.84,minf(p.y,q.y))
	if minf(absf(p.x),absf(q.x)) > 1.37 or maxf(p.y,q.y) < 0.22:
		point += curve
	# Split UVs around the outsole have different normals. Keep the rim continuous.
	if maxf(p.y,q.y) < 0.01 or (p.y < 0.3 and maxf(p.y,q.y)>0.22):
		point = (p+q)*0.5
	data[Mesh.ARRAY_VERTEX].append(point)
	data[Mesh.ARRAY_NORMAL].append((na+nb).normalized())
	for attr in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR]:
		data[attr].append(data[attr][a].lerp(data[attr][b],0.5))
	data[Mesh.ARRAY_TANGENT].append_array(data[Mesh.ARRAY_TANGENT].slice(a*4,a*4+4))
	var weights := {}
	for v in [a,b]:
		for k in range(v*4,v*4+4):
			var bone: int = data[Mesh.ARRAY_BONES][k]
			if data[Mesh.ARRAY_WEIGHTS][k] > 0:
				weights[bone] = weights.get(bone,0.0)+0.5*data[Mesh.ARRAY_WEIGHTS][k]
	assert(weights.size() <= 4)
	for k in 4:
		data[Mesh.ARRAY_BONES].append(weights.keys()[k] if k < weights.size() else 0)
		data[Mesh.ARRAY_WEIGHTS].append(weights.values()[k] if k < weights.size() else 0.0)
	return index

# Guides are relative to the skull center. Project each cross section back
# onto the curved scalp so a broad flat lock can hug the head from ear to ear.
const CENTER := Vector3(0,3.20,0)

static func shape_head(p: Vector3) -> Vector3:
	return CENTER + (p-CENTER)*Vector3(1.09,1.085,1.085) - Vector3.UP*0.022

static func shape_foot(p: Vector3) -> Vector3:
	var pivot := Vector3(signf(p.x)*0.334,0,-0.06)
	return pivot + (p-pivot)*Vector3(1.16,1.12,1.16)
const RADII := Vector3(0.448,0.578,0.525)

func scalp(offset: Vector3) -> Vector3:
	var u := (offset/RADII).abs()
	return offset / pow(pow(u.x,2.72)+pow(u.y,2.72)+pow(u.z,2.72),1.0/2.72)

func lock(p: Vector3, a: Vector3, b: Vector3, q: Vector3, width: float, depth: float, tone := 1.0, curl := 0.0) -> void:
	const STEPS := 19
	# Keep six arcs on the visible face and only three under the lock.
	const SIDES := 9
	var start := vertex_count
	# Stable offset for the fiber pattern on each lock.
	var phase := fposmod(start / float((STEPS+1)*SIDES) * 0.618034, 1.0)
	for i in STEPS+1:
		var t := float(i)/STEPS
		# Shift the crest along the guide to stagger neighboring tips.
		var skew := (phase - 0.5) * 0.44
		var u := t + skew * t * (1.0-t)
		var center := scalp(p.bezier_interpolate(a,b,q,u))
		# Follow the projected guide, including the turn over the crown.
		var axis := (scalp(p.bezier_interpolate(a,b,q,u+0.001)) -
			scalp(p.bezier_interpolate(a,b,q,u-0.001))).normalized()
		var side := axis.cross(center).normalized()
		var taper := pow(maxf(0.0001,sin(t*PI)),0.76 + phase*0.32)
		var bend := curl * sin(TAU*t) * taper
		var roll := sin(TAU*(t+phase)) * (0.16 + absf(curl)*3.0)
		var crest := taper * (1.0 + curl * 3.0 * sin(TAU*t))
		var root := smoothstep(0.0,0.24,t)*smoothstep(0.0,0.22,1.0-t)
		for j in SIDES:
			var angle := PI * (j/6.0 if j <= 6 else 1.0+(j-6)/3.0)
			var across := cos(angle)
			var surface := scalp(center + side*(width*across*taper + bend))
			var normal := (surface/(RADII*RADII)).normalized()
			var lift := depth * (0.19 + 0.81*sin(angle) + across*roll) * crest
			lift *= lerpf(1.0,root,smoothstep(0.065,0.135,depth)*0.72)
			var point := CENTER + surface + normal * (lift + 0.006 - 0.019*pow(1.0-taper,4.0))
			# Soften intersections by shading each lock as part of the same crown.
			var slope := side * (across-roll) * minf(0.48, depth/width) * (0.45+0.55*root)
			slope -= axis * cos(t*PI) * depth * 2.2
			var n := (head_bind.basis * (normal + slope)).normalized()
			var flow := axis + side * curl * TAU * cos(TAU*t) * taper
			var fiber := (head_bind.basis * flow).slide(n).normalized()
			strands.set_normal(n)
			strands.set_tangent(Plane(fiber, 1.0))
			var shade := tone * (0.92+0.08*sin(angle)) * (0.85+0.15*taper)
			strands.set_color(Color(shade,shade,shade,phase))
			strands.set_uv(Vector2(across,t))
			strands.add_vertex(head_bind * shape_head(point))
			vertex_count += 1
			if i > 0:
				var prev := start+(i-1)*SIDES+j
				var v := start+(i-1)*SIDES+(j+1)%SIDES
				for idx in [prev,v,prev+SIDES, v,v+SIDES,prev+SIDES]:
					strands.add_index(idx)

func sculpt(style: String) -> void:
	match style:
		"parted": straight_part()
		"swept": widow_peak()
		"crop": short_crop()
		"auburn": short_crop(true)
		"surf": wave()
		"curtain": commuter_cut(false)
		"bob": commuter_cut(true)

func straight_part() -> void:
	# Long overlapping blades fall diagonally from a part on the right.
	var part := Vector3(0.192,0.51,0.24)
	lock(Vector3(-0.41,0.03,0.21),Vector3(-0.43,0.38,0.32),Vector3(-0.18,0.51,0.43),part,0.14,0.073)
	lock(Vector3(-0.28,0.18,0.43),Vector3(-0.17,0.30,0.55),Vector3(-0.14,0.49,0.49),part,0.092,0.056)
	lock(Vector3(-0.174,0.15,0.48),Vector3(0.04,0.23,0.55),Vector3(-0.024,0.42,0.54),part,0.095,0.058,0.9)
	lock(Vector3(-0.115,0.148,0.50),Vector3(0.016,0.25,0.55),Vector3(0.11,0.42,0.54),part,0.067,0.064)
	lock(Vector3(-0.019,0.125,0.52),Vector3(0.12,0.25,0.53),Vector3(0.14,0.38,0.49),part,0.084,0.048)
	lock(Vector3(0.067,0.183,0.5),Vector3(0.14,0.27,0.53),Vector3(0.215,0.39,0.42),part,0.066,0.044,0.9)
	lock(Vector3(-0.214,0.194,0.46),Vector3(-0.09,0.24,0.55),Vector3(0.064,0.49,0.46),Vector3(0.19,0.55,0.09),0.055,0.057,0.95)
	lock(Vector3(0.401,0.014,0.24),Vector3(0.443,0.25,0.28),Vector3(0.37,0.4,0.42),part,0.095,0.049)
	for i in 5:
		var z := 0.25-i*0.125
		var tip := 0.04 + 0.085*sin(i*2.3)
		lock(Vector3(-0.38,tip,z-0.19),Vector3(-0.45,0.49,z+0.05),Vector3(-0.09,0.7,z+0.06),Vector3(0.18,0.51,z),0.142,0.042-i*0.003,0.95,0.008*cos(i*2.0))
		lock(Vector3(0.41,-0.015,z-0.1),Vector3(0.47,0.27,z),Vector3(0.41,0.5,z+0.06),Vector3(0.15,0.53,z),0.093,0.036,0.88)

func short_crop(side_sweep := false) -> void:
	# Offset the whorl and alternate the lengths down the back of the head.
	for i in 7:
		var x := (i-3)*.129
		var wave := sin(i*2.4)
		lock(Vector3(.09,.57,-.08),Vector3(x*.7+.12,.56,-.34),
			Vector3(x-.09,.18,-.55),Vector3(x*.94,-.32+.065*wave,-.44),
			.154,.079+.018*wave,.89+.07*wave,.036*wave)
	for s in [-1.0,1.0]:
		for j in 3:
			var h := j*.105
			lock(Vector3(s*.32,.13+h,.35),Vector3(s*.51,.08+h,.15),
				Vector3(s*.5,.26+h,-.28),Vector3(s*.29,-.12+h,-.42),
				.126,.045+.01*j,.85,.028*s)
	for i in 5:
		var x := (i-2)*.158
		if side_sweep:
			var roll := sin((i+.4)*.63)
			lock(Vector3(x-.04,.22+.11*roll,.53),Vector3(x+.24,.32,.56),
				Vector3(x+.18,.63,.19),Vector3(.08,.55,-.26),
				.168,.09+.066*roll,.89+.09*roll,-.05)
			continue
		lock(Vector3(x-.06,.24+.05*cos(i*2.0),.52),Vector3(x+.15,.48,.54),
			Vector3(x-.1,.65,.12),Vector3(.09,.53,-.28),
			.181,.121-.013*absf(i-2),.96,.042*cos(i*1.7))

func widow_peak() -> void:
	# V-shaped hairline, tall crest and close temples combed back.
	for s in [-1.0,1.0]:
		for i in 3:
			var y := i*0.072
			lock(Vector3(s*0.356,0.065+y,0.31),Vector3(s*0.45,0.38+y,0.18),Vector3(s*0.48,0.28+y,-0.21),Vector3(s*(0.31-i*0.06),-0.08+y,-0.39),0.106,0.03+i*0.004,0.78,0.018*s)
		for i in 3:
			var x: float = s*(0.014+i*0.103)
			lock(Vector3(x,0.244+i*0.071,0.49),Vector3(x+s*0.105+0.046,0.52,0.51),Vector3(x+s*0.17+0.08,0.72,-0.02),Vector3(x,0.18,-0.53),0.15,0.108-i*0.022+s*0.009,0.95,0.012*s)
	lock(Vector3(0,0.236,0.50),Vector3(-0.045,0.47,0.51),Vector3(0.17,0.78,0.14),Vector3(0.12,0.33,-0.44),0.177,0.144)
	lock(Vector3(-0.117,0.30,0.48),Vector3(-0.178,0.56,0.47),Vector3(0.12,0.65,-0.08),Vector3(0.04,0.22,-0.49),0.093,0.121,0.94,-0.018)

func wave() -> void:
	# Short sides, asymmetrical raised wave curling across the forehead.
	for s in [-1.0,1.0]:
		for i in 3:
			var y := 0.086*i
			lock(Vector3(s*0.365,0.093+y,0.33),Vector3(s*0.5,0.39+y,0.28),Vector3(s*0.50,0.15+y,-0.29),Vector3(s*0.3,0.11+y,-0.39),0.112,0.04+i*0.008,0.86,0.021)
	for i in 3:
		var x := -0.37+i*0.07
		lock(Vector3(x,0.29,0.30),Vector3(x-0.15,0.57,0.34),Vector3(x+0.10,0.56,-0.22),Vector3(x,0.12,-0.39),0.122,0.058+i*0.013)
	# Broad underlayers meet at the crown, with a few thinner curls crossing the part.
	for i in 4:
		var x := i*0.14-0.21
		lock(Vector3(x,0.345,0.45),Vector3(x+0.24,0.52,0.37),Vector3(x-0.18,0.64,-0.06),Vector3(x+0.07,0.16,-0.55),0.19,0.12-0.012*i,0.9)
	# Roll the front upward, then let it fold across the crown.
	lock(Vector3(-0.245,0.29,0.46),Vector3(-0.29,0.65,0.61),Vector3(0.72,0.49,0.42),Vector3(0.12,0.33,-0.47),0.156,0.162,1.0,0.057)
	lock(Vector3(-0.21,0.31,0.47),Vector3(-0.35,0.62,0.49),Vector3(0.39,0.64,0.22),Vector3(-0.14,0.38,-0.41),0.156,0.155,0.97)
	lock(Vector3(-0.18,0.31,0.49),Vector3(0.13,0.45,0.63),Vector3(0.53,0.56,0.31),Vector3(0.29,0.35,-0.32),0.102,0.092,0.95,-0.014)
	lock(Vector3(-0.24,0.29,0.5),Vector3(-0.12,0.57,0.63),Vector3(0.53,0.58,0.36),Vector3(0.23,0.41,-0.38),0.135,0.166,0.98,0.023)
	lock(Vector3(-0.23,0.28,0.46),Vector3(-0.16,0.61,0.55),Vector3(0.41,0.56,0.4),Vector3(0.07,0.56,-0.21),0.069,0.184)
	lock(Vector3(-0.27,0.31,0.42),Vector3(-0.42,0.49,0.48),Vector3(0.12,0.73,0.15),Vector3(-0.22,0.39,-0.35),0.094,0.128,0.92)
	lock(Vector3(-0.23,0.304,0.44),Vector3(-0.25,0.54,0.73),Vector3(0.23,0.39,0.54),Vector3(0.27,0.52,0.13),0.093,0.062,0.96,-0.01)
	lock(Vector3(-0.11,0.33,0.51),Vector3(0.27,0.52,0.47),Vector3(0.47,0.34,0.27),Vector3(0.41,0.09,-0.27),0.145,0.056,0.94,-0.013)
	lock(Vector3(-0.26,0.32,0.45),Vector3(-0.43,0.66,0.64),Vector3(0.33,0.34,0.58),Vector3(0.15,0.57,0.25),0.074,0.11,1.0,0.018)
	lock(Vector3(-0.27,0.28,0.45),Vector3(-0.08,0.46,0.72),Vector3(0.45,0.57,0.47),Vector3(0.35,0.42,-0.25),0.132,0.196,1.0,-0.008)

# Seven guides per side: the front three frame the face, the others wrap
# around the ear and nape. Their order is shared with sculpt_crown.py.
func commuter_cut(bob: bool) -> void:
	for s in [-1.0,1.0]:
		var part := Vector3(0.046 if bob else 0.0,0.56,0.12)
		for i in 3:
			var x: float = s*(0.09+0.135*i)
			if bob:
				lock(Vector3(x+0.055,0.222+0.014*sin(i*3.4+s),0.52),
					Vector3(x+0.14,0.33,0.56),Vector3(x,0.55,0.45),part+Vector3(x*0.32,0,-0.22),0.14,0.065+0.009*i)
			else:
				lock(Vector3(s*(0.29+0.052*i),0.19-0.065*i,0.43-0.07*i),
					Vector3(s*0.13,0.24,0.53),Vector3(s*(0.04+0.14*i),0.53,0.51),part,
					0.147,0.091-0.012*i,0.98,0.021*s)
		for i in 4:
			var z := 0.18-0.185*i
			var tip := -0.28-0.037*i if bob else 0.02-0.05*i
			lock(Vector3(s*(0.48-0.08*i),tip,z),Vector3(s*0.57,0.22,z+0.035),
				Vector3(s*0.39,0.58,z),Vector3(-s*0.16,0.5,z-0.09),0.184,0.093 if bob else 0.051,0.94)
