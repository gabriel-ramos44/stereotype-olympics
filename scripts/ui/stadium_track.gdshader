shader_type spatial;
uniform float bend = -0.060;

// Linear data: world X/Z normal, grain height and roughness.
uniform sampler2D aggregate : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 floor_position;
// World XZ center and longitudinal axis of each planted sole.
uniform vec4 footprints[12];
uniform int footprint_count = 6;
// Painted boxes ahead of the start line, one per lane. Alpha enables each one.
uniform vec4 lane_paint[6];
uniform vec2 paint_span;
void vertex() {
	// Bend in track space, then sample grain and foot contacts in world space.
	VERTEX.z -= bend * VERTEX.x * VERTEX.x;
	floor_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	vec4 grain = texture(aggregate, floor_position / 3.25);
	float relief = grain.b - 0.46;
	float lane = UV.y * 6.0;
	float aa = fwidth(lane);
	float edge = abs(fract(lane)-0.5) + relief*0.012;
	float paint = smoothstep(0.463-aa,0.463+aa,edge);
	paint = max(paint, 1.0-smoothstep(0.095-aa,0.095+aa,lane));
	vec2 slope = (grain.rg*2.0-1.0) * mix(0.85,0.50,paint);
	// A narrow raised lip follows the paint, including its filtered edges.
	vec3 lip = BINORMAL * ((2.0*fract(lane)-1.0)*paint*(1.0-paint)*0.55);
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.0,slope.y)+lip);
	float contact = 1.0;
	for (int i = 0; i < footprint_count; i++) {
		vec2 delta = floor_position - footprints[i].xy;
		vec2 axis = footprints[i].zw;
		vec2 local = vec2(dot(delta, axis), dot(delta, vec2(-axis.y, axis.x)));
		vec2 d = local * vec2(6.6, 11.5);
		float radius2 = dot(d,d);
		float falloff = 1.0 / (1.0 + 0.52 * radius2);
		contact *= 1.0 - falloff * (0.17 + 0.73 * falloff);
	}
	float cavity = 1.0 - 0.10*(1.0-smoothstep(0.0,0.46,grain.b));
	vec4 box = lane_paint[clamp(int(lane),0,5)];
	float line = fwidth(floor_position.y);
	float inside = smoothstep(paint_span.x-line,paint_span.x+line,floor_position.y+relief*0.02)
		* (1.0-smoothstep(paint_span.y-line,paint_span.y+line,floor_position.y+relief*0.02));
	ALBEDO = mix(mix(vec3(0.61,0.248,0.207),box.rgb,box.a*inside*0.94),vec3(0.94,0.90,0.81),paint)
		* (1.0+relief*0.24) * contact * cavity;
	ROUGHNESS = mix(grain.a-0.12,0.68,paint);
	SPECULAR = 0.25*contact;
}
