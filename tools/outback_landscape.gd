## Static, reusable meshes for the dry creek and distant escarpments.
extends "res://tools/courtyard_mesh.gd"

var rng := RandomNumberGenerator.new()

func limb(a: Vector3, b: Vector3, radius: float, taper: float) -> void:
	frame = Transform3D(Basis(Quaternion(Vector3.UP,(b-a).normalized())),(a+b)*.5)
	drum(Vector3.ZERO,radius,a.distance_to(b)+radius*.6,Color("dbbc94"),9,taper)
	frame = Transform3D.IDENTITY

# A blade ends in one triangle. Avoid sending a second, zero-area face
# through the colour and directional shadow passes.
func point_face(a: Vector3,b: Vector3,tip: Vector3,tint: Color,finish := Finish.MATTE) -> void:
	builder.set_normal((b-a).cross(tip-a).normalized())
	builder.set_color(tint)
	builder.set_uv(Vector2(finish,0))
	for p in [a,tip,b]: builder.add_vertex(p)

func leaves(at: Vector3, spread: float) -> void:
	var tone := Color("465b34").lerp(Color("95a650"),rng.randf())
	for i in 105:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var r := sqrt(rng.randf())
		var start := at+(dir*r*.73+Vector3.UP*(.43-r*r*.44+rng.randf_range(-.15,.16)))*spread
		var across := dir.cross(Vector3.UP)
		var bend := across*rng.randf_range(-.28,.28)
		var length := rng.randf_range(.54,1.12)
		var hue := tone.lightened(.19*(1.-r)).darkened(.17*rng.randf())
		var prev := start
		var width := across*.02
		for j in 4:
			var t := (j+1)*.25
			var point := start+spread*(dir*sin(t*2.1)*.39+bend*t-Vector3.UP*length*t*t)
			var w := (across+dir*t*.45)*spread*sin(PI*t)*.098
			if j==3:
				point_face(prev-width,prev+width,point,hue.darkened(.21*t),Finish.LEAF)
			else:
				face(prev-width,prev+width,point+w,point-w,hue.darkened(.21*t),Finish.LEAF)
			prev = point
			width = w

func boulder(seed_value: int) -> ArrayMesh:
	rng.seed = seed_value
	var outline := PackedVector3Array()
	for i in 14:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/14)
		outline.append(dir*rng.randf_range(.85,1.13)*Vector3(1,.9,.8))
	var prev := outline
	for level: Vector2 in [Vector2(.99,.43),Vector2(.80,.74),Vector2(.48,.91),Vector2(0,1)]:
		var ring := PackedVector3Array()
		for point in outline:
			var y := level.y*(1.+point.x*.19+point.z*.09+rng.randf_range(-.065,.065)*level.x)
			ring.append(point*level.x+Vector3(.18*y,y,-.07*y))
		for i in ring.size():
			var j := (i+1)%ring.size()
			face(prev[i],prev[j],ring[j],ring[i],Color("ab5131").lightened(level.y*.12))
		prev = ring
	return mesh()

func gum(seed_value: int) -> ArrayMesh:
	rng.seed = seed_value
	var elbow := Vector3(.52,2.85,.32)
	var fork := Vector3(.16,4.58,.65)
	var knee := elbow*.45+Vector3(-.27,0,.17)
	limb(Vector3.ZERO,knee,.386,1.26)
	limb(knee,elbow,.30,1.30)
	limb(elbow,fork,.25,1.39)
	for i in 6:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var base := elbow if i == 0 else fork
		var bend := base+dir*rng.randf_range(.84,1.67)+Vector3.UP*rng.randf_range(.9,2.7)
		var crook := base.lerp(bend,.54)+dir*.26
		limb(base,crook,.17,1.28)
		limb(crook,bend,.124,1.39)
		for j in 3:
			var tip := bend+dir.rotated(Vector3.UP,(j-1)*1.1)*1.26+Vector3.UP*rng.randf_range(.75,1.86)
			limb(bend,tip,.061,2.1)
			leaves(tip,rng.randf_range(.95,1.65))
	return mesh()

func spinifex() -> ArrayMesh:
	rng.seed = 651
	for i in 42:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
		var reach := rng.randf_range(.18,.86)
		var w := dir.cross(Vector3.UP)*.064
		var base := dir*reach*.35-Vector3.UP*.12
		var bend := dir*reach*.68+Vector3.UP*(.71-.55*reach)
		var tip := dir*reach+Vector3.UP*(1.-reach)*rng.randf_range(.65,1.25)
		var tint := Color("ac6829").lerp(Color("ffda74"),rng.randf())
		face(base-w,base+w,bend+w*.65,bend-w*.65,tint.darkened(.26))
		point_face(bend-w*.65,bend+w*.65,tip,tint)
	return mesh()

func mesa(seed_value: int) -> ArrayMesh:
	rng.seed = seed_value
	var outline := PackedVector3Array()
	for i in 42:
		outline.append(Vector3.RIGHT.rotated(Vector3.UP,i*TAU/42)*rng.randf_range(.86,1.09))
	var profile := [Vector2(1.65,0),Vector2(1.04,.41),Vector2(.91,.53),Vector2(.83,.56),Vector2(.78,.74),Vector2(.74,.77),Vector2(.69,.9),Vector2(.63,1.)]
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i+1)%outline.size()]
		var color := Color("a14432").lerp(Color("c36649"),rng.randf())
		for k in profile.size()-1:
			var p: Vector2 = profile[k]
			var q: Vector2 = profile[k+1]
			face(a*p.x+Vector3.UP*p.y,b*p.x+Vector3.UP*p.y,b*q.x+Vector3.UP*q.y,a*q.x+Vector3.UP*q.y,color.lightened(.14 if k in [0,2,4] else 0.))
		point_face(a*.63+Vector3.UP,b*.63+Vector3.UP,Vector3.UP,Color("db8052"))
	return mesh()
