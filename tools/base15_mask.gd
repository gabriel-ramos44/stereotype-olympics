extends RefCounted
## Classify the untouched bind mesh once, before any garment-specific fitting.
## A triangle touching a protected vertex stays whole, including at UV seams.
const HAND := 1
const FOREARM := 2
const FOOT := 4
const NECK := 8
const HEAD := 16
var regions := PackedByteArray()

func _init(data: Array, skin: Skin) -> void:
	var labels := PackedByteArray()
	for i in skin.get_bind_count():
		var bone := String(skin.get_bind_name(i)).trim_prefix("Left").trim_prefix("Right")
		if bone.begins_with("Hand"):
			labels.append(HAND)
		elif bone == "ForeArm":
			labels.append(FOREARM)
		elif bone in ["Foot","Toes"]:
			labels.append(FOOT)
		elif bone == "Neck":
			labels.append(NECK)
		elif bone == "Head":
			labels.append(HEAD)
		else:
			labels.append(0)
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	regions.resize(data[Mesh.ARRAY_VERTEX].size())
	for i in regions.size():
		var strongest := i*4
		for k in range(i*4+1,i*4+4):
			if weights[k] > weights[strongest]:
				strongest = k
		regions[i] = labels[bones[strongest]]

func pins(flags: int) -> PackedByteArray:
	var result := PackedByteArray()
	result.resize(regions.size())
	for i in regions.size():
		result[i] = int((regions[i] & flags) != 0)
	return result

func exposed(data: Array, protected_regions: int, visible: Callable) -> PackedInt32Array:
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	assert(points.size() == regions.size())
	var kept := PackedInt32Array()
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var group := regions[a] | regions[b] | regions[c]
		if (group & protected_regions) != 0 or visible.call((points[a]+points[b]+points[c])/3.0):
			kept.append_array(indices.slice(i,i+3))
	return kept
