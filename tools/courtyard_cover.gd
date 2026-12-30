extends "res://tools/courtyard_mesh.gd"
const IRON := Color("584639")
const RIVET := Color("ae9373")
const TEAL := Color("158e8b")

func crate(size: Vector3) -> ArrayMesh:
	var h := size*.5
	var rail := Color("ab6b3c")
	var strap := .105
	for side in 4:
		frame = Transform3D(Basis(Vector3.UP,side*PI*.5),Vector3.ZERO)
		var length := size.x if side%2 == 0 else size.z
		var front := h.z if side%2 == 0 else h.x
		var span := length-.28
		var count := maxi(3,roundi(span/.225))
		var pitch := span/count
		# Recessed boards with dark joints behind the timber frame.
		box(Vector3(0,0,front-.009),Vector3(length,.99,.02),Color("432516"))
		for i in count:
			var x := (i+.5)*pitch-span*.5
			var tint := Color("763e22").lerp(Color("a55c31"),fposmod(i*.61+side*.37,1.0))
			box(Vector3(x,0,front-.001),Vector3(pitch-.016,.721,.028),tint,.009,Finish.DOOR)
		for sign_y in [-1.0,1.0]:
			box(Vector3(0,sign_y*.43,front+.005),Vector3(span+.016,.14,.052),rail,.013,Finish.WOOD)
			box(Vector3(0,sign_y*.347,front+.01),Vector3(span,.024,.012),Color("522b17"))
		for sign_x in [-1.0,1.0]:
			var x: float = sign_x*(length*.5-.061)
			box(Vector3(x,0,front+.012),Vector3(.184,1.012,.048),IRON,.012,Finish.IRON)
			for y in [-.419,0,.419]:
				crate_bolt(Vector3(x,y,front+.036))
		if side%2 == 0:
			box(Vector3(0,0,front+.017),Vector3(strap,1.012,.037),IRON,.009,Finish.IRON)
			for y in [-.42,.42]:
				crate_bolt(Vector3(0,y,front+.036))
	frame = Transform3D.IDENTITY
	var pitch := size.z/5.0
	for row in 5:
		box(Vector3(0,h.y-.021,(row-2)*pitch),Vector3(size.x-.02,.05,pitch-.009),rail.darkened(.06*(row%3)),.009,Finish.WOOD)
	for x in [-h.x+.061,0.0,h.x-.061]:
		box(Vector3(x,h.y-.001,0),Vector3(strap if x==0 else .184,.034,size.z+.066),IRON,.009,Finish.IRON)
		for z in [-h.z+.11,h.z-.11]:
			box(Vector3(x,h.y+.016,z),Vector3(.044,.016,.044),RIVET,.007,Finish.IRON)
	return mesh()

func crate_bolt(at: Vector3) -> void:
	box(at,Vector3(.057,.057,.009),Color("31251e"),.004,Finish.IRON)
	box(at+Vector3.BACK*.006,Vector3(.042,.042,.016),RIVET,.01,Finish.IRON,Basis(Vector3.BACK,.785))

func coping(size: Vector3) -> ArrayMesh:
	box(Vector3.ZERO,size,Color("f4c787"),.043,Finish.PLASTER)
	box(Vector3(0,-.073,0),size*Vector3(.995,.19,.995),Color("bd7141"),.011,Finish.PLASTER)
	return mesh()

func dado(size: Vector3, plinth_at: Vector3, plinth_size: Vector3) -> ArrayMesh:
	var along_x := size.x > size.z
	var length := maxf(size.x,size.z)
	var front := minf(size.x,size.z)*.5
	box(plinth_at,plinth_size,Color("bc724d"),.024,Finish.PLASTER)
	box(plinth_at+Vector3.UP*.127,plinth_size*Vector3(1,.145,1)+Vector3(.022,0,.022),Color("de9760"),.011,Finish.PLASTER)
	var count := floori(length/.5)-1
	for side in 2:
		frame = Transform3D(Basis(Vector3.UP,side*PI+(0.0 if along_x else PI*.5)),Vector3.ZERO)
		box(Vector3(0,.8,front+.004),Vector3(count*.5,.261,.014),Color("9c613e"))
		for i in count:
			var at := Vector3((i-(count-1)*.5)*.5,.8,front+.015)
			var turquoise := (i-count/2)%2 != 0
			var hue := TEAL.lerp(Color("2ca99e"),fposmod(i*.37,1.0)) if turquoise else Color("f7ce8e")
			box(at,Vector3(.482,.237,.048),hue,.017,Finish.CERAMIC)
			if turquoise:
				box(at+Vector3.BACK*.024,Vector3(.107,.107,.009),hue.lightened(.22),0,Finish.CERAMIC,Basis(Vector3.BACK,PI*.25))
				box(at+Vector3.BACK*.03,Vector3(.069,.069,.006),hue,0,Finish.CERAMIC,Basis(Vector3.BACK,PI*.25))
	return mesh()


