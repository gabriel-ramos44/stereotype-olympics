extends "res://tools/courtyard_mesh.gd"
## Additional trim is built outside the physics meshes, in each house's space.
const STONE := Color("e3925d")
const LIGHT := Color("ffd298")
const FRAME := Color("804633")

func arch_point(t: float, radius: float, fluted: bool) -> Vector3:
	# Two curved halves meet at the crown. Scallops face the inset shutters.
	var u := absf(2*t-1)
	var cusp := .046*pow(absf(sin(PI*10*t)),2) if fluted else 0.0
	var a := u*PI*.5
	return Vector3(signf(t-.5)*sin(a),cos(a)*(1.0-.27*u),0)*(radius-cusp)

func arch(center: Vector3, radius: float) -> void:
	var inner := radius-.055
	for j in 40:
		var t := j/40.0
		var u := (j+1)/40.0
		var a := center+arch_point(t,inner,true)
		var b := center+arch_point(u,inner,true)
		var c := center+arch_point(u,radius+.085,false)
		var d := center+arch_point(t,radius+.085,false)
		var depth := Vector3.BACK*.355
		face(a,b,c,d,Color("793f2c"))
		face(a,b,b+depth,a+depth,Color("a45434"))
		face(d+depth,c+depth,b+depth,a+depth,STONE)
		face(d,c,c+depth,d+depth,LIGHT)
		builder.set_normal(Vector3.BACK)
		builder.set_color(Color("304861"))
		for point in [center,a,b]:
			builder.add_vertex(point)

# Bake the falloff inside the reveal into the vertex colours. The inner
# panels and the surrounding rails share edges, with no solid slab in front.
func timber_quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color) -> void:
	builder.set_uv(Vector2(Finish.DOOR,0))
	builder.set_normal((b-a).cross(c-a).normalized())
	for p: Vector3 in [a,c,b,a,d,c]:
		var lintel := smoothstep(.48,1.0,p.y/2.24)
		var bounce := 1.0-smoothstep(.1,.95,p.y)
		builder.set_color(tint*(1.0-.16*lintel+.055*bounce))
		builder.add_vertex(p)

func carved_panel(center: Vector3, width: float, height: float, timber: Color) -> void:
	var half := Vector2(width,height)*.5
	var corners := [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
	var prior := PackedVector3Array()
	# Inset from the edge, depth below the rail, baked cavity shading.
	var profile := [Vector3(0,0,1), Vector3(.072,0,1), Vector3(.084,.009,.82),
		Vector3(.089,.028,.72),Vector3(.102,.032,.67),Vector3(.119,.024,.87)]
	for step: Vector3 in profile:
		var ring := PackedVector3Array()
		for corner: Vector2 in corners:
			var xy := (half-Vector2.ONE*step.x)*corner
			ring.append(center+Vector3(xy.x,xy.y,-step.y))
		if not prior.is_empty():
			for i in 4:
				var j := (i+1)%4
				timber_quad(prior[i],prior[j],ring[j],ring[i],timber*step.z)
		prior = ring
	timber_quad(prior[0],prior[1],prior[2],prior[3],timber*.88)

func opening(bounds: AABB, rounded: bool, door: bool, index: int) -> void:
	var width := bounds.size.x
	var base := bounds.position.y
	var x := bounds.get_center().x
	var top := bounds.end.y
	var z := bounds.position.z+.158
	var radius := width*.5 if rounded else 0.0
	var head := top-radius
	var center := Vector3(x,(head+base)*.5,z)
	var h := head-base
	var reveal := Color("b97147")
	for side in [-1,1]:
		var jamb := center+Vector3(side*width*.5,0,.163)
		box(jamb,Vector3(.137,h,.352),reveal,.012)
		box(jamb+Vector3(0,0,.168),Vector3(.147,h,.055),Color("eda46e"),.015)
		box(jamb+Vector3(-side*.068,0,-.102),Vector3(.052,h,.093),Color("723e29"),.008)
	if rounded:
		arch(Vector3(x,head,z),radius)
	else:
		box(Vector3(x,top,z+.158),Vector3(width+.16,.153,.373),reveal,.015)
		box(Vector3(x,top+.074,z+.321),Vector3(width+.24,.088,.104),STONE,.016)
	if door:
		box(center,Vector3(width,h,.016),Color("43241c"))
		box(Vector3(x,base+.033,z+.217),Vector3(width+.14,.108,.47),Color("be8e69"),.018)
		var pitch := (width-.154)*.5
		for side in [-1,1]:
			var leaf := Vector3(x+side*pitch*.5,base+.086,z+.059)
			var timber := Color("ad5936").darkened(.021*(index%3))
			var span := h-.164
			var bottom := span*.456
			carved_panel(leaf+Vector3.UP*bottom*.5,pitch-.012,bottom,timber)
			carved_panel(leaf+Vector3.UP*(bottom+span)*.5,pitch-.012,span-bottom,timber)
			var latch := leaf+Vector3(-side*(pitch*.5-.058),bottom,.014)
			box(latch,Vector3(.057,.122,.022),Color("653e27"),.008,Finish.IRON)
			box(latch+Vector3.BACK*.024,Vector3(.042,.073,.046),Color("e3a34d"),.014,Finish.IRON)
		return
	var blue := Color("547899")
	var dark := Color("253e58")
	box(center,Vector3(width-.085,h,.036),dark)
	var columns := 4 if width>2.2 else (1 if width<.86 else 2)
	var pitch := (width-.12)/columns
	# Keep arched windows paired per house, independent of the 4/6-module cycles.
	var lattice := rounded and index % 5 != 3
	for i in columns:
		var at := center+Vector3((i-(columns-1)*.5)*pitch,0,.043)
		if lattice:
			var step := pitch/3
			for row in floori((h-.05)/step):
				var shade := 1.0-.35*smoothstep(.64,1.0,(row+1)*step/h)
				for col in 3:
					var middle := at+Vector3((col-1)*step,(row+.5)*step-h*.5+.02,0)
					for k in 4:
						var angle := PI*.5*k+PI*.25
						var dir := Vector3(cos(angle),sin(angle),0)
						var p := middle+dir*step*.331
						var u := dir*.012
						var v := Vector3.BACK.cross(dir)*step*.38
						face(p-u-v,p+u-v,p+u+v,p-u+v,Color("65869c")*shade)
		else:
			var rows := maxi(3,roundi(h/.138))
			for j in rows:
				var shade := 1.0-.32*smoothstep(.66,1.0,(j+1.0)/rows)
				box(at+Vector3.UP*((j+.5)/rows-.5)*h,Vector3(pitch-.047,h/rows*.83,.046),blue*shade,0,Finish.MATTE,Basis(Vector3.RIGHT,.22))
	for i in columns+1:
		box(center+Vector3((i-columns*.5)*pitch,0,.074),Vector3(.067,h,.066),blue)
	for level in [base,base+h*.5,head]:
		box(Vector3(x,level,z+.078),Vector3(width-.076,.072,.072),blue)
	if rounded:
		box(Vector3(x,head+radius*.43,z+.05),Vector3(.065,radius*.86,.062),blue)
		for side in [-1,1]:
			box(Vector3(x+side*radius*.31,head+radius*.26,z+.039),Vector3(.05,radius*.79,.05),blue,0,Finish.MATTE,Basis(Vector3.BACK,-side*.85))
	box(Vector3(x,base-.019,z+.218),Vector3(width+.29,.13,.528),STONE,.023)
	for side in [-1,1]:
		box(Vector3(x+side*width*.38,base-.148,z+.333),Vector3(.114,.157,.182),reveal,.023)
	if base>2.8 and (index+int(x>0))%4 == 1:
		planter(Vector3(x,base+.05,z+.294),.8)
func planter(at: Vector3, scale: float, include_pot := true) -> void:
	var prev := frame
	frame.origin = frame*at
	frame.basis *= Basis.from_scale(Vector3.ONE*scale)
	if include_pot:
		drum(Vector3(0,.185,0),.28,.37,Color("b9502d"),10,.68)
		drum(Vector3(0,.365,0),.304,.09,Color("ef9252"),10)
	for j in 37:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,j*2.4)
		var start := Vector3.UP*.40
		var mid := start + dir*(.18+.075*sin(j)) + Vector3.UP*(.2+.12*cos(j*4.1))
		var end := mid+dir*(.18+.083*cos(j)) + Vector3.UP*(.29*sin(j*2.79)-.15)
		var edge := dir.cross(Vector3.UP)*.126
		var tint := Color("286845").lerp(Color("aed33c"),fposmod(j*.618,1))
		var bend := mid+Vector3.UP*.048
		face(start,bend,end,mid+edge,tint,Finish.LEAF)
		face(start,mid-edge,end,bend,tint.lightened(.14),Finish.LEAF)
		if j%6 == 0:
			drum(mid+Vector3.UP*.107,.079,.092,Color("ff9442"),6,.58,Finish.LEAF)
	frame = prev

func canopy(x: float, y: float, span: float) -> void:
	var strips := 9
	var w := span/strips
	for i in strips:
		var color := Color("228e81") if i%2 == 0 else Color("e89558")
		var p := Vector3(x-span*.5+i*w,y,-.59)
		var across := Vector3.RIGHT*w
		for j in 6:
			var angle := PI*.5*(j+1)/6.0
			var q := Vector3(p.x,y-.51*(1.0-cos(angle)),-.59+1.07*sin(angle))
			face(p,q,q+across,p+across,color)
			p = q
		for j in 5:
			var a := p+across*j/5.0
			var b := a+across/5.0
			face(a,a-Vector3.UP*(.095+.09*sin(PI*j/5)),b-Vector3.UP*(.095+.09*sin(PI*(j+1)/5)),b,color)
	for side in [-1,1]:
		box(Vector3(x+side*span*.45,y-.55,-.04),Vector3(.046,.047,1.02),FRAME)

func hanging_garden(at: Vector3, seed_index: int) -> void:
	var prev := frame
	frame.origin = frame*at
	box(Vector3(0,.09,-.12),Vector3(1.22,.18,.58),STONE,.025)
	box(Vector3(0,.29,-.09),Vector3(1.08,.28,.41),Color("b85432"),.035)
	box(Vector3(0,.42,-.09),Vector3(1.15,.075,.46),Color("e69358"),.016)
	for j in 11:
		var phase := seed_index*1.41+j*2.39
		var count := 5 + int((11.0+4.0*cos(seed_index*1.3))*pow(.5+.5*sin(phase),2))
		var p := Vector3((j-5)*.099,.44,-.08)
		for k in count:
			var t := (k+1)*.094
			var q := Vector3((j-5)*.102+.056*sin(phase+t*6.0),
				.44+.16*sin(minf(t*6.0,PI))-maxf(t-.23,0.0),
				-.08+.36*minf(t*4.0,1.0)+.045*cos(phase+t*5.0))
			var stem := Vector3.RIGHT*.009
			face(p-stem,q-stem,q+stem,p+stem,Color("465924"),Finish.LEAF)
			for side in [-1,1]:
				var a := phase+float(side)*k*1.72
				var tip := q+Vector3(side*(.139+.065*cos(a)),.115*sin(a)-.093,.066+.05*cos(a))
				var mid := q.lerp(tip,.46)
				var edge := Vector3(.042*side,.081,.042*sin(a))
				var ridge := mid+Vector3.BACK*.037
				var tint := Color("214727").lerp(Color("9db936"),.5+.45*sin(a*3.3))
				face(q,mid-edge,tip,ridge,tint,Finish.LEAF)
				face(q,ridge,tip,mid+edge,tint.lightened(.08),Finish.LEAF)
			p = q
	frame = prev

func roof(width: float, floors: int, index: int) -> ArrayMesh:
	var y := floors*2.8
	# Projecting chajjas with recessed terracotta brackets.
	for level in range(1,floors+1):
		var h := level*2.8
		box(Vector3(0,h-.064,-.255),Vector3(width+.048,.124,.55),STONE)
		box(Vector3(0,h+.025,-.255),Vector3(width+.05,.087,.60),LIGHT)
		if level == floors and index%3 != 2:
			# A recessed terracotta band with sandstone diamonds.
			box(Vector3(0,h+.26,-.13),Vector3(width,.39,.26),Color("b56341"))
			box(Vector3(0,h+.48,-.13),Vector3(width+.04,.095,.39),LIGHT,.016)
			var motifs := 12 if index%2 == 0 else 16
			var pitch := width/motifs
			for i in motifs:
				var u := Vector3((i-(motifs-1)*.5)*pitch,h+.26,.016)
				box(u,Vector3(.19,.19,.052),STONE,0,Finish.MATTE,Basis(Vector3.BACK,PI*.25))
				box(u+Vector3.BACK*.031,Vector3(.093,.093,.025),Color("90452d"),0,Finish.MATTE,Basis(Vector3.BACK,PI*.25))
		if level == mini(2,floors) and index%4 != 2:
			var side := 1 if index%2 == 0 else -1
			hanging_garden(Vector3(side*(width*.5-.78),h+.055,.12),index)
		for side in [-1,1]:
			box(Vector3(side*(width*.5-.16),h-1.42,-.345),Vector3(.21,2.55,.366),Color("f0ab73"))
			box(Vector3(side*(width*.5-.16),h-.21,-.255),Vector3(.323,.163,.478),STONE)
	if index%3 == 1 and index%4 != 1:
		canopy(0,2.7,width*.71)
	elif index%4 == 2:
		canopy(0,2.72,2.46)
	if index%4 == 0 or index%5 == 3:
		var x := width*.25 if index%2 == 0 else -width*.25
		var base := Vector3(x,y+.955,-1.69)
		box(base-Vector3.UP*.47,Vector3(1.55,.95,1.55),STONE)
		drum(base+Vector3.UP*.72,.699,1.44,Color("474247"),16)
		for belt in [.12,.42,1.02,1.32]:
			drum(base+Vector3.UP*belt,.733,.072,Color("65585a"),16)
		drum(base+Vector3.UP*1.526,.49,.19,Color("4f4948"),16,1.42)
		drum(base+Vector3.UP*1.66,.28,.11,Color("292a30"),12)
	if index%3 == 2:
		box(Vector3(0,y+.97,-.58),Vector3(width,.16,.48),STONE)
		for i in 10:
			var x := (i-4.5)*width*.096
			box(Vector3(x,y+1.29,-.58),Vector3(.31,.31,.13),LIGHT,0,Finish.MATTE,Basis(Vector3.BACK,.7854))
			box(Vector3(x,y+1.29,-.505),Vector3(.16,.16,.04),STONE,0,Finish.MATTE,Basis(Vector3.BACK,.7854))
		box(Vector3(0,y+1.56,-.58),Vector3(width,.15,.31),LIGHT)
		planter(Vector3(-width*.29,y+1.63,-.58),1.36)
		planter(Vector3(-width*.11,y+1.63,-.58),.94)
	return mesh()

