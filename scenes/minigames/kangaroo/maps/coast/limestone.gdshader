shader_type spatial;
render_mode diffuse_burley;
uniform vec4 rock_tint : source_color = vec4(0.48, 0.35, 0.20, 1.0);
uniform vec4 top_tint : source_color = vec4(0.69, 0.61, 0.43, 1.0);
varying vec3 world_point;
varying vec3 world_normal;
void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 p = world_point;
	float strata = sin(p.y*1.7+sin(p.x*.41+p.z*.29)*1.3+sin(p.z*.93)*.6);
	float seam = smoothstep(.85,.99,strata)*(.05+.06*sin(p.x*.81+p.z*.62));
	float grain = sin(p.x*31.0+p.z*17.0)*sin(p.z*27.0+p.y*43.0) * .025;
	float top = smoothstep(.55, .91, world_normal.y);
	float layer = p.y + .34*sin(p.x*.32+p.z*.22)+.12*sin(p.z*1.37);
	float bed = smoothstep(.14,.88,.5+.5*sin(layer*1.61+.65*sin(layer*3.)));
	vec3 stone = rock_tint.rgb * vec3(1.13,1.01,.95) * (.89 + .117*bed - seam*.62 + grain);
	float salt = smoothstep(-8.9, -6.0, p.y);
	stone *= mix(.62, 1.0, salt);
	vec3 cap = mix(top_tint.rgb*vec3(1.21,1.05,.89),vec3(.31,.39,.145),smoothstep(5.,11.,p.y));
	ALBEDO = mix(stone, cap * (1.0 + grain), top);
	float recess = smoothstep(.06,.72,-world_normal.y);
	ALBEDO *= 1.-.33*recess-.08*seam;
	float bounce = 1.-smoothstep(-9.6,2.,p.y);
	EMISSION = stone*.075+vec3(.015,.094,.105)*bounce*(1.-top);
	ROUGHNESS = .94;
}
