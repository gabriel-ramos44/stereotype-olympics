shader_type spatial;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 axis = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
	vec3 across = abs(axis.x) > 0.5 ? vec3(0,0,1) : vec3(1,0,0);
	vec2 p = vec2(dot(world, across), world.y);
	float stain = texture(weather, p * 0.19).r;
	vec2 uv = p * vec2(1.35, 2.1);
	float grain = texture(weather, uv).r;
	vec2 relief = vec2(texture(weather, uv + vec2(0.006,0)).r,
		texture(weather, uv + vec2(0,0.009)).r);
	vec2 slope = (grain - relief) * 0.38;
	// Three cut blocks per bay, with every third joint under a pilaster.
	float block = p.x / 1.5;
	float tint = fract(sin(floor(block) * 43.73) * 971.0);
	vec2 local = vec2((fract(block)-0.5)*1.5, p.y-0.36);
	vec2 edge = vec2(0.75,0.36) - abs(local) + (grain-0.5)*0.018;
	float aa = clamp(fwidth(p.x)*0.5, 0.001, 0.04);
	float joint = smoothstep(0.009-aa,0.014+aa,min(edge.x,edge.y));
	vec2 bevel = 1.0-smoothstep(vec2(0.008), vec2(0.047), edge);
	slope += sign(local)*bevel*0.95*joint;
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*(across*slope.x+vec3(0,slope.y,0)));
	float damp = 1.0-smoothstep(0.04,0.34,p.y+(stain-0.5)*0.42);
	float contact = (0.48+0.52*joint)*(1.0-0.67*exp(-max(p.y,0.0)*13.0));
	vec3 stone = vec3(0.24,0.29,0.33)*(0.68+0.24*tint+0.26*stain+0.14*grain);
	stone *= 1.0+0.14*max(bevel.x,bevel.y)*joint;
	ALBEDO = stone*contact*(1.0-0.26*damp);
	AO = contact;
	ROUGHNESS = mix(0.83,0.31,damp*joint)+0.12*(grain-0.5);
}
