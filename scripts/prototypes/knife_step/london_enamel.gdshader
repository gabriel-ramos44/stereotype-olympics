shader_type spatial;
render_mode specular_schlick_ggx;

void fragment() {
	float glow = UV.x;
	float rim = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	vec3 paint = COLOR.rgb;
	ALBEDO = paint*(1.0-glow);
	ROUGHNESS = mix(0.36,0.23,glow);
	SPECULAR = 0.42*(1.0-glow);
	float centre = 1.0-abs(UV.y*2.0-1.0);
	EMISSION = paint*(0.072+glow*(0.47+0.43*UV.y+0.32*centre))
		+ vec3(0.09,0.095,0.135)*rim;
}
