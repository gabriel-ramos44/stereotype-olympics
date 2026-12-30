shader_type spatial;

// Shared by the opaque carriage surfaces. Positions are in carriage metres.
uniform vec4 tint : source_color;
uniform int finish : hint_enum("Vinyl", "Fabric", "Glass", "Panel", "Diffuser", "Housing", "Metal", "Gasket");
uniform vec2 reader;
uniform vec2 seats[6];
uniform int occupied_count;
uniform float bench_center;
uniform float bay_length;
varying vec3 point;
varying vec3 local;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local = VERTEX;
}

// Small, stable flecks in the vinyl and seat fabric.
float grain(vec2 p) {
	vec3 q = fract(vec3(floor(p).xyx) * vec3(.1031,.1030,.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z) - .5;
}

// Distance to the closest fluorescent strip along each wall.
float lamp_gap(float z) {
	float offset = mod(z-bench_center+3.95,bay_length)-3.95;
	float window = abs(abs(offset)-1.1)-.86;
	float door = abs(mod(z-bench_center+3.55+bay_length*.5,bay_length)-bay_length*.5)-.96;
	float map_lamp = abs(z-bench_center-2.83)-.5;
	return z < -3.50 ? abs(z+4.18)-.415 : min(map_lamp,min(window,door));
}

// Soft occlusion around occupied seats only. Shoes sit in front of the cushion.
float seat_contact(bool floor_level) {
	float mask = 0.0;
	for (int i=0; i<6; i++) {
		if (i>=occupied_count) break;
		vec2 delta = point.xz-seats[i];
		delta.x *= sign(seats[i].x);
		delta.x += floor_level ? .31 : -.12;
		mask = max(mask,1.0-smoothstep(.08,.54,length(delta*vec2(.94,1.1))));
	}
	return mask;
}

void fragment() {
	vec3 paint = tint.rgb;
	vec3 glow = vec3(0.0);
	float rough = .65;
	float x = abs(point.x);
	float z = point.z;
	float bay = abs(mod(z - bench_center + bay_length*.5, bay_length) - bay_length*.5);
	float pool = 1.0 - smoothstep(1.1,4.2,abs(z-reader.y));
	if (finish == 0) {
		float bench = 1.0 - smoothstep(2.14,2.65,bay);
		float occlusion = smoothstep(1.48,2.12,x)*bench;
		// The passenger turns in place. Keep the diffuse footprint rotationally symmetric.
		float contact = 1.0 - smoothstep(.10,.62,length(point.xz-reader));
		contact = max(contact,.74*seat_contact(true));
		float grain_value = grain(point.xz*56.0) * smoothstep(.65,.95,abs((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).y));
		paint *= (.89 + .072*pool + .045*grain_value) * (1.0-.42*occlusion-.43*contact);
		paint *= .77+.23*smoothstep(-4.85,-4.15,z);
		// Broad reflected ceiling strips and cooler spill from the window bays.
		float gap = lamp_gap(z);
		float side = length(vec2(x-1.23, max(0.0,gap+.57)*.83));
		float rear = length(vec2(z+3.02,max(0.0,min(x,abs(x-1.45))-.16)*.91));
		float dist = min(side,rear) + .045*grain_value;
		float strip = .73*(1.0-smoothstep(.0,.59,dist)) + .27*(1.0-smoothstep(.0,.27,dist));
		strip *= (.89+.21*grain_value) * (1.0-smoothstep(1.77,2.08,x));
		glow = (vec3(.67,.51,.36)*strip + vec3(.026,.061,.082)*bench*smoothstep(.55,1.6,x))*(1.0-occlusion)*(1.0-.86*contact);
		rough = .58 + .07*grain_value;
	} else if (finish == 1) {
		float edge = smoothstep(.33,.44,abs(local.z));
		float crease = 1.0-smoothstep(.0,.24,abs(point.y-.34)+abs(x-2.60));
		float nap = grain(vec2(point.x+point.y,z)*65.0);
		vec2 corner = abs(local.xz)-vec2(.216,.310);
		float seam = length(max(corner,vec2(0.0))) + min(max(corner.x,corner.y),0.0)-.065;
		float piping = 1.0-smoothstep(.002,.014,abs(seam));
		float stitch = 1.0-smoothstep(.0,.011,abs(seam+.017));
		if (tint.r > tint.b) {
			paint = vec3(.91,.386,.303);
		}
		paint *= (1.0-.15*edge-.38*crease+.13*nap+.135*piping-.135*stitch);
		paint *= 1.0-.41*seat_contact(false);
		paint *= .83+.17*smoothstep(.32,.86,point.y);
		float rim = 1.0-max(dot(NORMAL,VIEW),0.0);
		glow = paint*(.15+.31*rim*rim+.18*smoothstep(.60,1.0,point.y));
		rough = .91;
	} else if (finish == 2) {
		if (z < -4.5) {
			// A single recessed strip per end pane, offset toward the aisle.
			float door = 1.0-step(.8,x);
			float lateral = abs(x-1.56);
			float offset = mix(lateral, x, door);
			float y = point.y - mix(1.58,1.72,door);
			float d = length(vec2(max(0.0,offset-mix(.22,.11,door)),y));
			float blue = 1.0-smoothstep(.0,.59,abs(point.y-1.65));
			paint = vec3(.052,.24,.42);
			glow = vec3(.033,.162,.272)+vec3(.143,.344,.41)*blue;
			glow += vec3(.22,.33,.43)*(1.0-smoothstep(.0,.22,d));
			glow += vec3(.50,.57,.65)*(1.0-smoothstep(.005,.046,d));
			rough = .38;
		} else {
			float across = point.x + point.z + .48*point.y;
			float band = abs(fract(across*.46)-.5);
			float reflection = 1.0-smoothstep(.02,.135,band);
			float line = abs(point.y-1.87+.04*local.x);
			float stops = abs(fract(across*1.61)-.5);
			float tube = (1.0-smoothstep(.24,.43,stops))*(1.0-smoothstep(.006,.051,line));
			float halo = (1.0-smoothstep(.0,.25,line))*(1.0-smoothstep(.28,.5,stops));
			float blue = 1.0-smoothstep(.0,.54,abs(point.y-1.71));
			paint = vec3(.052,.24,.42);
			glow = vec3(.033,.162,.272)+vec3(.143,.344,.41)*blue;
			glow += vec3(.08,.15,.18)*reflection + vec3(.14,.27,.33)*halo + vec3(.47,.54,.63)*tube;
			glow += vec3(.08,.11,.14)*(1.0-smoothstep(.01,.055,abs(point.y-1.33)));
			// Secondary reflection of the warm carriage along the lower glass.
			float sill = 1.0-smoothstep(.0,.21,abs(point.y-1.20));
			glow += vec3(.106,.085,.065)*sill;
			glow *= .82+.18*smoothstep(.0,.16,2.115-point.y);
			rough = .38;
		}
	} else if (finish == 3) {
		bool rear = z < -4.50;
		float gap = rear ? min(x,abs(x-1.73))-.64 : lamp_gap(z);
		float door = smoothstep(2.23,2.69,bay)*smoothstep(-3.8,-3.4,z);
		float lamp_y = rear ? 2.65 : mix(2.59,2.76,max(door,smoothstep(4.1,4.8,z)));
		float d = length(vec2(max(0.0,gap),point.y-lamp_y));
		float wash = 1.0-smoothstep(.0,1.23,d);
		float halo = 1.0-smoothstep(.05,.32,d);
		float lower = smoothstep(.0,1.54,point.y);
		paint = mix(vec3(.99,.91,.83),vec3(1.,.95,.87),lower);
		glow = vec3(.269,.222,.181) + vec3(.29,.198,.098)*(wash+.95*halo);
		// Warm bounce on vertical enamel, independent of which wall is cut away.
		float vertical = 1.0-abs((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y);
		glow += vec3(.145,.111,.069)*vertical*(1.0-wash);
		if (tint.r > .89 && abs(point.y-.86)<.055 && (rear || x>2.60)) {
			paint = vec3(.075,.58,.56);
			glow = vec3(.012,.085,.08);
		}
	} else if (finish == 4) {
		paint = vec3(.38,.31,.24);
		glow = vec3(1.0,.965,.83);
	} else if (finish == 5) {
		paint = vec3(.70,.61,.52);
		glow = vec3(.31,.22,.14);
		rough = .38;
	} else if (finish == 6) {
		vec3 n = (INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz;
		float stripe = 1.0-smoothstep(.0,.28,abs(dot(n,vec3(.42,.79,.44))-.43));
		float edge = 1.0-smoothstep(.04,.37,dot(NORMAL,VIEW));
		paint = vec3(.66,.62,.57);
		glow = vec3(.164,.137,.126)+vec3(.53,.49,.45)*(stripe+.38*edge);
		rough = .31;
		METALLIC = .24;
	} else {
		paint = vec3(.27,.235,.22);
		glow = vec3(.079,.063,.061);
	}
	ALBEDO = paint;
	ROUGHNESS = rough;
	EMISSION = glow;
}
