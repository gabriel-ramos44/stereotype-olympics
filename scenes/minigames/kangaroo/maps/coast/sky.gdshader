shader_type sky;
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_direction = vec3(.660,.358,-.660);

void sky() {
	vec3 dir = normalize(EYEDIR);
	float elevation = asin(clamp(dir.y,0.,1.));
	float sun = clamp(dot(dir,sun_direction),0.,1.);
	float facing = max(dot(dir.xz,normalize(sun_direction.xz)),0.);
	vec3 horizon = mix(vec3(.67,.85,1.),vec3(1.,.86,.70),pow(facing,4.));
	vec3 color = mix(horizon,vec3(.17,.47,.83),smoothstep(.0,.36,elevation));
	color = mix(color,vec3(.045,.25,.66),smoothstep(.24,1.25,elevation));
	color += vec3(1.,.68,.34)*pow(sun,24.)*.21;

	// Cylindrical projection keeps the distant banks rounded at the horizon.
	vec2 uv = vec2(SKY_COORDS.x+.13,clamp(elevation*.82,.002,.998));
	vec2 vapor = textureLod(clouds,uv,.45).rg;
	float light = smoothstep(.14,.96,vapor.g/max(vapor.r,.01));
	float warmth = .21+.79*pow(sun,3.);
	vec3 base = mix(vec3(.55,.65,.84),vec3(.86,.72,.73),warmth);
	vec3 top = mix(vec3(.995,.978,.955),vec3(1.08,.915,.765),warmth);
	vec3 cloud = mix(base,top,light);
	cloud += vec3(.4,.29,.16)*pow(sun,12.)*(1.-vapor.r);
	color = mix(color,cloud,vapor.r*smoothstep(.018,.15,elevation));
	color += vec3(1.,.74,.46)*pow(sun,175.)*.44;
	color += vec3(1.,.91,.72)*smoothstep(.99958,.99985,sun)*2.;
	COLOR = mix(vec3(.18,.54,.78),color,smoothstep(-.1,.015,dir.y));
}
