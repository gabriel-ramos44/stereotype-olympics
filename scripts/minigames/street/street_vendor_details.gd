extends "res://scripts/minigames/street/street_shop_details.gd"
## Decorative pieces share geometry. Keep tableware in the table's moving frame.
const BRASS := Color("d88b37")
const TIRE := Color("373034")

func _init() -> void:
	super()
	if shapes.has("rim"):
		return
	var rim := TorusMesh.new()
	rim.inner_radius = 0.42
	rim.outer_radius = 0.50
	rim.rings = 20
	rim.ring_segments = 6
	shapes["rim"] = rim
	var tube := CylinderMesh.new()
	tube.height = 1.0
	tube.radial_segments = 14
	shapes["tube"] = tube

func rod(a: Vector3,b: Vector3,width: float,color: Color) -> void:
	var axis := b-a
	piece((a+b)*0.5,Vector3(width,axis.length(),width),color,"tube",Basis(Quaternion(Vector3.UP,axis.normalized())))

func coffee(p: Vector3) -> void:
	piece(p+Vector3.UP*0.115,Vector3(0.17,0.23,0.17),Color("bb7239"),"tube")
	piece(p+Vector3.UP*0.23,Vector3(0.18,0.025,0.18),CREAM,"tube")
	piece(p+Vector3.UP*0.245,Vector3(0.15,0.014,0.15),Color("542815"),"tube")
	rod(p+Vector3.UP*0.24,p+Vector3(0.048,0.39,0),0.021,CORAL)

func parasol_trim(at: Vector3) -> void:
	for i in 10:
		var angle := Basis(Vector3.UP,TAU*i/10)
		var edge := at+angle*Vector3.BACK*1.02-Vector3.UP*0.215
		rod(edge,at+Vector3.UP*0.24,0.024,Color("84c59c"))
		rod(edge,at+angle*Basis(Vector3.UP,TAU/10)*Vector3.BACK*1.02-Vector3.UP*0.215,0.055,CREAM)
	piece(at+Vector3.UP*0.25,Vector3.ONE*0.18,GOLD,"round")

func woven_bins(at: Vector3) -> void:
	for i in 2:
		var base := at+Vector3(0.62*i,0,0.34*i)
		var count := 9-3*i
		for j in count:
			piece(base+Vector3.UP*(0.035+j*0.07),Vector3(0.59,0.071,0.59),BRASS if j%2 else Color("ecad52"),"tube")
		piece(base+Vector3.UP*(0.07*count),Vector3(0.65,0.07,0.65),CREAM,"tube")
		piece(base+Vector3.UP*(0.07*count+0.04),Vector3(0.55,0.04,0.55),BRASS,"tube")

func flower_bike(at: Vector3) -> void:
	var rear := at+Vector3(-0.64,0.43,0)
	var front := at+Vector3(0.64,0.43,0)
	var saddle := at+Vector3(-0.24,1.04,0)
	var crank := at+Vector3(-0.12,0.36,0)
	var stem := at+Vector3(0.47,1.16,0)
	for hub in [rear,front]:
		piece(hub,Vector3.ONE*0.86,TIRE,"rim",Basis(Vector3.RIGHT,PI/2))
		for i in 6:
			var d := Basis(Vector3.BACK,i*PI/6)*Vector3.RIGHT*0.38
			rod(hub-d,hub+d,0.013,CREAM)
		piece(hub,Vector3.ONE*0.12,BRASS,"round")
	for pair in [[rear,saddle],[rear,crank],[crank,saddle],[crank,stem],[stem,front],[saddle,stem]]:
		rod(pair[0],pair[1],0.065,JADE)
	rod(stem-Vector3.BACK*0.29,stem+Vector3.BACK*0.29,0.055,TIRE)
	rod(crank,at+Vector3(0,0,0.31),0.034,TIRE)
	piece(saddle,Vector3(0.34,0.13,0.24),TIRE,"round")
	basket(rear+Vector3(-0.09,0.47,0),PINK)
	basket(front+Vector3(0.12,0.47,0),GOLD)

func basket(at: Vector3, color: Color) -> void:
	for i in 6:
		var diameter := 0.45+i*0.035
		piece(at+Vector3.UP*(i*0.07),Vector3(diameter,0.071,diameter),BRASS if i%2==0 else Color("ffc064"),"tube")
	for i in 12:
		var spin := Basis(Vector3.UP,i*2.4)
		var tip := at+spin*Vector3(0.29-i*0.018,0.51+i*0.026,0)
		rod(at+Vector3.UP*0.32,tip,0.052,JADE)
		piece(tip-Vector3.UP*0.09,Vector3(0.30,0.115,0.16),Color("649627"),"round",spin)
		piece(tip,Vector3(0.165,0.19,0.165),color.lightened((i%4)*0.14),"round")

func bread_cart() -> void:
	canopy(Vector3(-0.68,2.21,-0.30),2.70,JADE,true)
	for x in [-1.85,0.49]:
		rod(Vector3(x,0.03,-0.76),Vector3(x,2.38,-0.76),0.08,WOOD)
		rod(Vector3(x,0.03,0.24),Vector3(x,2.08,0.24),0.08,WOOD)
	piece(Vector3(-0.90,0.46,0.70),Vector3(1.65,0.90,0.70),WOOD)
	piece(Vector3(-0.90,0.48,1.065),Vector3(1.48,0.63,0.04),CREAM)
	piece(Vector3(-0.90,0.94,0.70),Vector3(1.78,0.09,0.82),BRASS)
	for level in 2:
		var y := 1.01+level*0.32
		piece(Vector3(-1.17,y,0.59),Vector3(1.15,0.05,0.52),CREAM)
		for i in 3:
			var bread := Vector3(-1.53+0.36*i,y+0.135,0.62)
			piece(bread,Vector3(0.25,0.22,0.52),Color("f7a431"),"round")
			for j in [-1,0,1]:
				piece(bread+Vector3(0,0.10,0.11*j),Vector3(0.16,0.025,0.034),CREAM,"round")
	for x in [-1.73,-0.61]:
		rod(Vector3(x,1,0.47),Vector3(x,1.42,0.47),0.04,WOOD)
	for x in [-1.59,-0.21]:
		piece(Vector3(x,0.22,1.10),Vector3.ONE*0.42,TIRE,"rim",Basis(Vector3.RIGHT,PI/2))
	piece(Vector3(-0.9,0.48,1.10),Vector3(0.74,0.29,0.08),BRASS,"round")
	piece(Vector3(-0.9,0.48,1.14),Vector3(0.69,0.065,0.05),JADE)
