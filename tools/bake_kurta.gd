extends SceneTree
## Run after tools/sculpt_kurta.py. Keep skin weights, topology and UVs intact.
const DIR := "res://assets/characters/outfits/saffron_kurta/"

func _initialize() -> void:
	var error := preload("res://tools/garment_bands.gd").save_detail("kurta",DIR+"detail.res")
	if error != OK:
		quit(error)
		return
	var data := preload("res://assets/characters/body.res").surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var p := vertices[i]
		var x := absf(p.x)
		if p.y > 2.54 or x > 1.30:
			continue
		# Use bind positions so duplicated seam vertices move together.
		if p.y < 1.48:
			var leg := smoothstep(0.23,0.49,p.y)*(1.0-smoothstep(1.13,1.46,p.y))
			var radial := Vector2(x-0.26,p.z).normalized()
			var fullness := leg * smoothstep(0.01,0.15,x) * (0.041+0.006*sin(30*p.y+5*p.z))
			p.x += signf(p.x)*radial.x*fullness
			p.z += radial.y*fullness
		elif x > 0.4:
			var arm := smoothstep(0.40,0.58,x)*(1.0-smoothstep(1.23,1.30,x))
			var cuff := smoothstep(1.09,1.15,x)*(1.0-smoothstep(1.22,1.26,x))
			var radial := Vector2(p.y-2.363+0.065*x,p.z-0.036).normalized()
			var lift := arm*(0.022+0.006*sin(32*x+7*p.z))+cuff*0.009
			p.y += radial.x*lift
			p.z += radial.y*lift
		else:
			var hem := smoothstep(1.48,1.54,p.y)*(1.0-smoothstep(1.54,1.76,p.y))
			p.x *= 1.0+0.09*hem
			p.z *= 1.0+0.12*hem
			var collar := 2.04+1.55*x
			p.z += 0.035*(1.0-smoothstep(0.0,0.105,absf(p.y-collar)))*smoothstep(0.10,0.18,p.z)
		vertices[i] = p
	data[Mesh.ARRAY_VERTEX] = vertices
	preload("res://tools/garment_bands.gd").new().fit(data,"kurta")
	var outfit := ArrayMesh.new()
	outfit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	quit(ResourceSaver.save(outfit,DIR+"tailored.res",ResourceSaver.FLAG_COMPRESS))
