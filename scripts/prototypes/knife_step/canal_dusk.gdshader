shader_type sky;

uniform sampler2D cloud_map : repeat_enable, filter_linear;
uniform vec3 horizon : source_color = vec3(0.99,0.57,0.43);
uniform vec3 twilight : source_color = vec3(0.27,0.29,0.61);
uniform vec3 zenith : source_color = vec3(0.028,0.058,0.21);

void sky() {
	float h = max(EYEDIR.y,0.0);
	vec3 dusk = mix(horizon,twilight,smoothstep(0.015,0.28,h));
	dusk = mix(dusk,zenith,smoothstep(0.20,0.68,h));
	// Sparse stars in a stereographic projection without a longitude seam.
	vec2 grid = EYEDIR.xz / (1.0+h) * 94.0;
	float seed = fract(52.982 * fract(dot(floor(grid),vec2(0.06711,0.005837))));
	float star = (1.0-smoothstep(0.0,0.105,length(fract(grid)-0.5))) * step(0.968,seed);
	COLOR = dusk+star*smoothstep(0.22,0.46,h)*0.74;
	if (h > 0.06) {
		// Premultiplied sky layer baked by tools/bake_knife_light.gd.
		float pole = 1.0-0.5/float(textureSize(cloud_map,0).y);
		vec2 uv = vec2(atan(EYEDIR.z,EYEDIR.x)/TAU+0.5,min(asin(min(h,1.0))*2.0/PI,pole));
		vec4 clouds = texture(cloud_map,uv);
		COLOR = COLOR*(1.0-clouds.a)+clouds.rgb;
	}
	COLOR = mix(vec3(0.085,0.10,0.18),COLOR,smoothstep(-0.14,0.035,EYEDIR.y));
}
