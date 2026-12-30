shader_type spatial;
uniform vec4 wood_tint : source_color = vec4(.39,.32,.23,1.0);
uniform bool painted = false;
varying vec3 local_point;
varying vec3 world_normal;
void vertex() {
	local_point = VERTEX;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 p = local_point.xz;
	float plank = p.x/.36;
	float groove = 1.0-smoothstep(0.0,.018+fwidth(plank),abs(fract(plank)-.5));
	float grain = sin(p.y*22.0+sin(p.x*18.0)*2.0)*.016;
	float weathering = sin(floor(plank)*13.37)*.055;
	vec3 wood = wood_tint.rgb*(1.0-groove*.22+grain+weathering);
	if (painted) {
		float stripe = step(.72, fract(local_point.y * .48));
		wood = mix(wood, vec3(.10,.33,.35), stripe*.72);
	}
	ALBEDO = wood * mix(.77,1.14,smoothstep(.4,.9,world_normal.y));
	ROUGHNESS = .9;
}
