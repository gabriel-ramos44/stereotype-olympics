extends SceneTree
## Rebuild after changing cover placement: --headless --script tools/bake_india_contacts.gd
## Store local floor visibility in one channel, independent of sun direction.
const SIZE := 1024
const OUTPUT := "res://assets/environment/india_contacts.res"

func _initialize() -> void:
	var court: Node3D = load("res://scenes/environment/courtyard_structure.tscn").instantiate()
	var floor_box: BoxShape3D = court.get_node("Floor/Collision").shape
	var span := Vector2(floor_box.size.x, floor_box.size.z)
	var mask := Image.create(SIZE, SIZE, false, Image.FORMAT_L8)
	mask.fill(Color.WHITE)
	for body in court.get_children():
		if not body is StaticBody3D or body.name == &"Floor":
			continue
		var box: BoxShape3D = body.get_node("Collision").shape
		var center := Vector2(body.position.x, body.position.z)
		var half := Vector2(box.size.x, box.size.z) * .5
		var bounds := Rect2(center - half, half * 2).grow(1.0)
		var start := Vector2i(((bounds.position / span + Vector2.ONE * .5) * SIZE).floor())
		var end := Vector2i(((bounds.end / span + Vector2.ONE * .5) * SIZE).ceil())
		for y in range(maxi(0,start.y), mini(SIZE,end.y)):
			for x in range(maxi(0,start.x), mini(SIZE,end.x)):
				var point := ((Vector2(x,y) + Vector2.ONE * .5) / SIZE - Vector2.ONE * .5) * span
				var distance := ((point - center).abs() - half).max(Vector2.ZERO).length()
				var occlusion := .31 * exp(-distance * 15.0) + .18 * exp(-distance * 4.5)
				mask.set_pixel(x,y,Color.WHITE * minf(mask.get_pixel(x,y).r, 1.0-occlusion))
	court.free()
	mask.generate_mipmaps()
	quit(ResourceSaver.save(ImageTexture.create_from_image(mask), OUTPUT, ResourceSaver.FLAG_COMPRESS))
