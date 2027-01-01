// Beach, cliffs and dry hills around the bay. UV.x is the distance inland from the shore circle.
shader_type spatial;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec3 up;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
}

float noise(vec2 p) {
	return texture(noise_map, p / 32.0).r;
}

void fragment() {
	float patches = noise(world.xz * 0.16);
	float middle = noise(world.xz * 0.7);
	float small = noise(world.xz * 3.1);
	float near = 1.0 - smoothstep(25.0, 75.0, length(VERTEX));
	vec3 sand = mix(vec3(0.56, 0.41, 0.265), vec3(0.67, 0.51, 0.34), patches);
	sand *= 1.0 + 0.09 * (small - 0.5) * near + 0.06 * (middle - 0.5);
	float ripple = sin(UV.x * 7.0 + middle * 6.0);
	sand *= 1.0 + 0.035 * ripple * near * smoothstep(4.0, 9.0, UV.x);
	float tide = UV.x + (middle - 0.5) * 1.3;
	float wet = 1.0 - smoothstep(2.1, 3.3, tide);
	sand = mix(sand, vec3(0.37, 0.27, 0.175), wet * 0.8);
	sand += vec3(0.10, 0.09, 0.07) * (1.0 - smoothstep(0.0, 0.35, abs(tide - 3.5))) * smoothstep(0.4, 0.6, small);

	float bend = noise(world.xz * 0.22) * 2.6;
	float bed = noise(vec2((world.y + bend) * 1.15, 3.0));
	float fine = noise(vec2((world.y + bend) * 3.6, (world.x + world.z) * 0.1));
	vec3 cliff = mix(vec3(0.43, 0.205, 0.115), vec3(0.70, 0.44, 0.26), smoothstep(0.2, 0.8, bed)) * (0.86 + 0.26 * fine);
	// Beds are sharp on the cliffs and fade on the hills behind, which would look like marble.
	float hills = smoothstep(26.0, 48.0, UV.x);
	cliff = mix(cliff, vec3(0.52, 0.325, 0.19) * (0.9 + 0.2 * middle), hills * 0.8);
	float steep = 1.0 - smoothstep(0.62, 0.84, up.y);
	vec3 scrub = mix(vec3(0.49, 0.35, 0.20), vec3(0.34, 0.31, 0.14), smoothstep(0.3, 0.75, patches * 0.6 + middle * 0.4));
	vec3 ground = mix(sand, scrub, smoothstep(3.0, 6.5, world.y + (middle - 0.5) * 2.0));
	ALBEDO = mix(ground, cliff, steep);
	EMISSION = ALBEDO * 0.05;
	ROUGHNESS = mix(0.95, 0.5, wet * (1.0 - steep));
	SPECULAR = 0.2;
}
