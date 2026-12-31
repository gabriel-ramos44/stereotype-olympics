shader_type spatial;
render_mode world_vertex_coords, specular_disabled;

uniform mat4 track_inverse;
uniform float bend;
uniform float half_width;
// Bend centre and radius of an oval track. Zero radius keeps the single curved lane edge.
uniform vec3 oval;
uniform vec2 far_shade = vec2(5.0,7.65);
varying vec2 field;

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float patch_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = smoothstep(vec2(0.0),vec2(1.0),fract(p));
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),t.x),
		mix(hash(cell+vec2(0,1)),hash(cell+vec2(1,1)),t.x),t.y)-0.5;
}

void vertex() {
	field = VERTEX.xz;
	// Keep the entire turf below the running surface.
	VERTEX.y += 0.024 * patch_noise(field * 1.7);
}

void fragment() {
	vec2 local = (track_inverse * vec4(field.x,0.0,field.y,1.0)).xz;
	float border = -half_width - local.y + bend*local.x*local.x;
	if (oval.z > 0.0) {
		vec2 away = field-oval.xy;
		border = abs((away.y > 0.0 ? abs(away.x) : length(away))-oval.z)-half_width;
	}
	float broad = patch_noise(field*vec2(1.6,2.3));
	float tuft = patch_noise(field*vec2(11.0,8.0));
	float fine = patch_noise(field*vec2(69.0,21.0)) * (1.0-smoothstep(6.0,11.0,-VERTEX.z));
	float cut = sin(4.36*dot(field,vec2(0.444,0.896)) + broad*0.9 + tuft*0.4);
	float roll = smoothstep(-0.75,0.75,cut)-0.5;
	vec2 slope = vec2(0.62*tuft+0.88*fine,0.12*roll+0.32*broad-0.34*fine);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*vec3(slope.x,0.0,slope.y));
	float shade = 0.74+0.26*smoothstep(0.0,0.13,border+0.035*tuft);
	shade *= 1.0-0.35*smoothstep(far_shade.x,far_shade.y,-field.y+0.6*broad);
	vec3 blades = mix(vec3(0.32,0.51,0.13),vec3(0.525,0.58,0.178),smoothstep(0.58,1.08,shade+0.18*broad));
	ALBEDO = blades*(1.0+0.21*roll+0.24*broad+0.34*tuft+0.35*fine)*shade;
	ROUGHNESS = 1.0;
}
