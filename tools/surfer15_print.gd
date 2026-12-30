extends RefCounted
## Artwork coordinates are millimetres in the garment bind pose. Paint the
## panels before baking to the packed atlas so motifs cross UV seams.
static func hibiscus() -> String:
	var flower := ""
	for i in 5:
		flower += '<g transform="rotate(%d)"><path fill="#f77c70" d="M0 5 C-45 -12 -78 -68 -36 -83 Q-23 -104 -4 -92 Q20 -107 37 -83 C69 -69 45 -17 0 5Z"/>' % (72*i)
		flower += '<path fill="#ffa18a" d="M1 0 Q-49 -50 -33 -75 L-7 -21 L-9 -83 L5 -26 Q15 -60 32 -73 Q21 -21 1 0Z"/>'
		flower += '<path fill="#dc5753" d="M0 0 L-15 -34 L-4 -24 L2 -50 L8 -20 L22 -32 L9 -4Z"/></g>'
	flower += '<circle r="14" fill="#ffe4a0"/><path d="M0 0 Q33 -10 52 -42" fill="none" stroke="#fff3af" stroke-width="5"/>'
	for p in [Vector2(44,-37),Vector2(58,-41),Vector2(51,-51),Vector2(39,-28)]:
		flower += '<circle cx="%d" cy="%d" r="5" fill="#ffdf72"/>' % [p.x,p.y]
	return flower

static func palm() -> String:
	var leaves := '<path d="M0 95 Q-12 -5 0 -93" stroke="#bfdda3" stroke-width="5" fill="none"/>'
	for i in 5:
		for s in [-1,1]:
			leaves += '<path transform="translate(-4 %d) scale(%d 1)" fill="%s" d="M0 0 Q-3 -32 %d -54 Q34 -14 0 0Z"/>' % [80-i*31+5*s,s,"#e9e59c" if s>0 else "#9edab0",63-i*6]
	return leaves + '<path fill="#dce79c" d="M-4 -51 Q-18 -98 7 -121 Q15 -86 -4 -51Z"/>'

static func panel(back: bool) -> Image:
	var flowers := [[-310,2025,1.68,22],[297,1730,1.65,-30],[-65,2355,1.1,18]] if back else [[287,2140,1.57,20],[-310,1745,1.68,-30],[465,1480,1.0,0]]
	var leaves := [[-262,1640,1.5,-42],[260,2140,1.64,56],[510,1930,0.94,-15],[-550,2260,1.3,32],[10,1880,1.3,-23],[121,1520,0.87,39],[-452,1825,0.91,21]] if back else [[-245,2090,1.44,-48],[311,1810,1.34,51],[107,1565,1.12,-27],[-493,1990,1.03,24],[532,2275,1.18,-48],[-440,1528,1.0,62],[-654,2040,0.78,-50],[485,1930,0.7,-17],[-116,1850,0.75,22],[20,2420,0.83,-40]]
	# Dedicated sleeve motif in the unused top band.
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="2000" height="1400"><rect width="2000" height="1400" fill="#078da4"/>'
	for motif in leaves+flowers:
		svg += '<g transform="translate(%d %d) rotate(%d) scale(%.3f)">' % [1000+motif[0],2700-motif[1],motif[3],motif[2]]
		svg += (palm() if motif in leaves else hibiscus())+"</g>"
	svg += '<g transform="translate(1820 138) scale(1.26)">'+hibiscus()+'</g>'
	if not back:
		svg += '<path d="M-0 0" fill="none"/><path d="M959 442 H1041 V1300 H959Z" fill="#087e99"/><path d="M966 450 V1300 M1034 450 V1300" stroke="#49afba" stroke-width="3"/>'
		for y in [514,710,910,1110]:
			svg += '<g transform="translate(1000 %d)"><circle cy="6" r="26" fill="#145675"/><circle r="23" fill="#d58c32"/><circle cy="-3" r="19" fill="#ffda73"/><circle cx="-6" cy="-9" r="6" fill="#fff6cf"/></g>' % y
	var img := Image.new()
	var err := img.load_svg_from_string(svg+"</svg>")
	assert(err == OK)
	return img
