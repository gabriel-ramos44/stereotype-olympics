extends "res://tools/base15_textures.gd"
const Print = preload("res://tools/surfer15_print.gd")
var front := Print.panel(false)
var back := Print.panel(true)

func apply(outfit: Appearance, base: Array) -> void:
	var identity := preload("res://scripts/characters/face_identity.gd").new()
	bake_skin(outfit,base,identity)
	outfit.shirt = garment(outfit.shirt,"shirt",1024)
	outfit.shorts = garment(outfit.shorts,"shorts",512)
	bake_limbs(outfit,1024)

func pigment(label: String,p: Vector3) -> Color:
	var x := absf(p.x)
	var y := p.y
	var z := p.z
	match label:
		"shirt":
			if z>0.03 and p.x>0.34 and y>1.34 and y<1.62:
				return Color("078da4") # A front flower was cut by the side seam here.
			var trim := y-1.941-0.58*(x-0.50)
			if x>0.475 and y>1.80 and trim<0.075:
				return Color("056982") if trim<0.056 else Color("68c4bd")
			var panel := front if z > 0.03 else back
			var color := panel.get_pixel(clampi(roundi(1000.0+1000.0*p.x),0,1999),clampi(roundi(2700.0-1000.0*y),0,1399))
			# Project each outer sleeve along its side, not across the front/back split.
			if x>0.60 and absf(z-0.035)<0.16 and absf(y-2.185)<0.132:
				var motif := front.get_pixel(roundi(1820+1000*(z-0.035)),roundi(138+1000*(2.185-y)))
				var mix_in := smoothstep(0.60,0.68,x)
				color = color.lerp(motif,mix_in)
			if z>0.16 and y>2.20 and x<0.35:
				if x<0.10+(y-2.20)*0.86:
					color = Color("087e94")
			return color*(0.98+0.022*sin(675*p.x)*sin(675*y))
		"shorts":
			y += 0.06
			var hem := 1.0-smoothstep(1.134,1.155,y)
			var seam := exp(-absf(y-1.155)*130)+0.46*exp(-absf(z-0.045)*110)
			var stitch := exp(-absf(y-1.101)*260)*smoothstep(-0.3,0.0,sin(205*(x+z)))
			return Color("efc89a")*(0.99+0.09*hem-0.24*seam+0.18*stitch+0.022*sin(32*x+3*sin(y*19)))
		_:
			return super.pigment(label,p)
