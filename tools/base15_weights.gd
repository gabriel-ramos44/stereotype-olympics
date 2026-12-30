extends RefCounted
## Offline weight transfer for short sleeves and shorts in the final A-pose.
enum Part { SHIRT, SHORTS, FIELD_SUIT }
var hip_blend := Vector2(1.13,1.46)
var body: Array
var grid := {}
var bone_names: Array[String] = []

func _init(donor: Array, skin: Skin) -> void:
	body = donor
	for i in skin.get_bind_count():
		bone_names.append(skin.get_bind_name(i))
	for i in body[Mesh.ARRAY_VERTEX].size():
		var key := cell(body[Mesh.ARRAY_VERTEX][i])
		if not grid.has(key):
			grid[key] = []
		grid[key].append(i)

func cell(p: Vector3) -> Vector3i:
	return Vector3i((p/0.24).floor())

func bind(data: Array, part: Part) -> void:
	var joints := PackedInt32Array()
	var weights := PackedFloat32Array()
	var field: Array[Dictionary] = []
	for point in data[Mesh.ARRAY_VERTEX]:
		field.append(transfer(point,part))
	if part in [Part.SHIRT, Part.FIELD_SUIT]:
		smooth_sleeves(data,field)
	for w in field:
		var keys := w.keys()
		keys.sort_custom(func(a,b): return w[a] > w[b])
		var total := 0.0
		for k in mini(4,keys.size()):
			total += w[keys[k]]
		for k in 4:
			joints.append(keys[k] if k < keys.size() else 0)
			weights.append(w[keys[k]]/total if k < keys.size() else 0.0)
	data[Mesh.ARRAY_BONES] = joints
	data[Mesh.ARRAY_WEIGHTS] = weights


# Spread shoulder rotation along the connected cloth, never across the waist cut.
func smooth_sleeves(data: Array, field: Array[Dictionary]) -> void:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var neighbors: Array[PackedInt32Array] = []
	neighbors.resize(points.size())
	for i in range(0,indices.size(),3):
		for k in 3:
			var a := indices[i+k]
			var b := indices[i+(k+1)%3]
			neighbors[a].append(b)
			neighbors[b].append(a)
	for w in field:
		var total := 0.0
		for key in w:
			total += w[key]
		for key in w:
			w[key] /= total
	for step in 10:
		var next := field.duplicate()
		for i in points.size():
			var p := points[i]
			var strength := 0.65*smoothstep(1.56,1.85,p.y)*smoothstep(0.20,0.40,absf(p.x))
			if strength <= 0.0 or neighbors[i].is_empty():
				continue
			var w := {}
			for key in field[i]:
				w[key] = field[i][key]*(1.0-strength)
			for j in neighbors[i]:
				for key in field[j]:
					w[key] = w.get(key,0.0)+field[j][key]*strength/neighbors[i].size()
			next[i] = w
		field.assign(next)

func transfer(p: Vector3, part: Part) -> Dictionary:
	if part == Part.FIELD_SUIT:
		return field_suit(p)
	var center := cell(p)
	var field := {}
	var points: PackedVector3Array = body[Mesh.ARRAY_VERTEX]
	for x in range(-1,2):
		for y in range(-1,2):
			for z in range(-1,2):
				for i in grid.get(center+Vector3i(x,y,z),[]):
					var q := points[i]
					if absf(q.x)>0.61 and q.y<1.68:
						continue # Never transfer finger weights to the shorts.
					if p.y < 1.92 and absf(p.x)<0.57 and absf(q.x)>0.51 and q.y>1.56:
						continue
					var d := p.distance_squared_to(q)
					if d > 0.085:
						continue
					var influence := exp(-d/0.009)
					for j in range(i*4,i*4+4):
						var joint: int = body[Mesh.ARRAY_BONES][j]
						var label := bone_names[joint]
						if "Hand" in label or "Foot" in label or "Toes" in label:
							continue
						if ("Arm" in label or "Shoulder" in label) and p.y < 2.18:
							var sleeve := smoothstep(1.86,2.14,p.y)
							var lateral := smoothstep(0.50,0.70,absf(p.x))
							var arm_factor := maxf(sleeve,lateral*smoothstep(1.79,1.94,p.y))
							if arm_factor <= 0.0:
								continue
							field[joint] = field.get(joint,0.0)+influence*body[Mesh.ARRAY_WEIGHTS][j]*arm_factor
							continue
						if part == Part.SHORTS and p.y < 1.29 and "Leg" in label and (p.x>0) != label.begins_with("Left"):
							continue
						field[joint] = field.get(joint,0.0)+influence*body[Mesh.ARRAY_WEIGHTS][j]
	assert(not field.is_empty(),str(p))
	return field

# Use one continuous field on the two sides of the belt and boot seams.
func field_suit(p: Vector3) -> Dictionary:
	var side := "Left" if p.x>0 else "Right"
	var x := absf(p.x)
	var y := p.y
	var field := {}
	if y < 1.14 or (y < 1.48 and x < 0.59):
		var hip := smoothstep(hip_blend.x,hip_blend.y,y)
		var leg := smoothstep(0.68,0.97,y)
		var ankle := smoothstep(0.15,0.48,y)
		var toe := smoothstep(0.18,0.40,p.z)*(1.0-smoothstep(0.05,0.22,y))
		field = {"Hips":hip,side+"UpLeg":leg*(1.0-hip),side+"Leg":ankle*(1.0-leg),
			side+"Foot":(1.0-ankle)*(1.0-toe),side+"Toes":toe}
	elif x > 0.55 and y < 2.04:
		var elbow := smoothstep(1.78,2.09,y)
		var cuff := 1.0-smoothstep(1.42,1.64,y)
		field = {side+"Hand":cuff,side+"ForeArm":1.0-cuff-elbow,side+"Arm":elbow}
	else:
		return transfer(p,Part.SHIRT)
	var result := {}
	for name in field:
		if field[name]>0:
			var joint := bone_names.find(name)
			assert(joint>=0,name)
			result[joint]=field[name]
	return result
