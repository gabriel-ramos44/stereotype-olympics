uniform vec3 feet[6];
uniform int fighter_count = 0;

float fighter_visibility(vec3 point) {
	float shade = 0.0;
	for (int i = 0; i < fighter_count; i++) {
		vec3 d = point-feet[i];
		float radius2 = dot(d.xz,d.xz);
		float contact = 1.0-smoothstep(0.0,0.19,radius2);
		float ambient = 1.0-smoothstep(0.0,0.54,radius2);
		// Fade with separation so jumps and the two levels never share a shadow.
		shade = max(shade,(contact*0.35+ambient*0.16)*(1.0-smoothstep(0.06,0.68,abs(d.y))));
	}
	return 1.0-shade;
}
