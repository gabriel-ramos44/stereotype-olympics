shader_type sky;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;

void sky() {
	vec3 direction = normalize(EYEDIR);
	float height = max(direction.y,0.0);
	float elevation = asin(clamp(height,0.,1.));
	vec3 color = mix(vec3(.79,1.03,1.32),vec3(.11,.57,1.25),smoothstep(.015,.31,elevation));
	color = mix(color,vec3(.043,.216,.76),smoothstep(.25,1.18,elevation));
	vec2 uv = vec2(SKY_COORDS.x,clamp(elevation*.72756,.002,.998));
	vec2 cloud = textureLod(clouds,uv,.65).rg;
	float shade = smoothstep(.12,.86,cloud.g/max(.01,cloud.r));
	vec3 vapor = mix(vec3(.57,.68,.96),vec3(1.55,1.37,1.23),shade);
	color = mix(color,vapor,cloud.r*smoothstep(.04,.187,elevation));
	if (LIGHT0_ENABLED) {
		float alignment = max(dot(direction,LIGHT0_DIRECTION),0.0);
		color += vec3(1.0,.76,.45)*pow(alignment,180.0)*.23;
		color += vec3(1.0,.91,.72)*smoothstep(.9995,.99985,alignment)*1.7;
	}
	COLOR = mix(vec3(.48,.35,.24),color,smoothstep(-.16,.015,direction.y));
}
