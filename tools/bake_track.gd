extends SceneTree
## Offline seamless rubber aggregate. Run with --headless --script tools/bake_track.gd.
const SIZE := 1024
const MASK := SIZE - 1
var heights := PackedFloat32Array()
var rng := RandomNumberGenerator.new()

func grain(radius: float) -> void:
	var center := Vector2(rng.randf(),rng.randf())*SIZE
	var axis := Vector2.from_angle(rng.randf()*TAU)/radius
	var cross_axis := axis.orthogonal()*rng.randf_range(1.0,1.9)
	var lift := rng.randf_range(0.48,1.0)*sqrt(radius/5.0)
	var span := ceili(radius)+1
	for y in range(int(center.y)-span,int(center.y)+span+1):
		for x in range(int(center.x)-span,int(center.x)+span+1):
			var offset := Vector2(x,y)-center
			var u := offset.dot(axis)
			var v := offset.dot(cross_axis)
			var d := u*u+v*v
			if d < 1.0:
				var idx := (y&MASK)*SIZE+(x&MASK)
				heights[idx] = maxf(heights[idx],lift*(1.0-d*d))

func _initialize() -> void:
	rng.seed = 720
	heights.resize(SIZE*SIZE)
	for i in 85000:
		grain(rng.randf_range(1.5,5.6))
	var pixels := PackedByteArray()
	pixels.resize(SIZE*SIZE*4)
	for y in SIZE:
		for x in SIZE:
			var i := y*SIZE+x
			var dx := heights[y*SIZE+((x-1)&MASK)]-heights[y*SIZE+((x+1)&MASK)]
			var dz := heights[((y-1)&MASK)*SIZE+x]-heights[((y+1)&MASK)*SIZE+x]
			var n := Vector3(dx,1.0,dz).normalized()
			var h := heights[i]
			pixels[4*i] = roundi(127.5*(1+n.x))
			pixels[4*i+1] = roundi(127.5*(1+n.z))
			pixels[4*i+2] = roundi(255*minf(h,1.0))
			pixels[4*i+3] = roundi(255*(0.91-0.35*h+0.04*rng.randf()))
	var image := Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RGBA8,pixels)
	image.generate_mipmaps()
	quit(ResourceSaver.save(ImageTexture.create_from_image(image),"res://assets/environment/track_rubber.res",ResourceSaver.FLAG_COMPRESS))
