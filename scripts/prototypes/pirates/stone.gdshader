// Layered rock of the bay: warm beds, dark seams, a wet foot and dry scrub on top.
shader_type spatial;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform float greenery = 1.0;
varying vec3 world;
varying vec3 up;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float noise(vec2 p) {
	return texture(noise_map, p / 32.0).r;
}

void fragment() {
	float bend = noise(world.xz * 0.35) * 1.1;
	float layer = world.y + bend;
	float bed = noise(vec2(layer * 1.25, 7.0));
	float fine = noise(vec2(layer * 9.0, (world.x + world.z) * 0.25));
	vec3 stone = mix(vec3(0.42, 0.205, 0.115), vec3(0.70, 0.45, 0.265), smoothstep(0.2, 0.8, bed));
	stone *= 0.92 + 0.14 * fine;
	// Upright cracks.
	float crack = noise(vec2((world.x - world.z) * 1.5 + bend, world.y * 0.22));
	stone *= 1.0 - 0.2 * smoothstep(0.05, 0.0, abs(crack - 0.5)) * (1.0 - smoothstep(0.5, 0.8, up.y));
	float spots = noise(world.xz * 1.7 + world.y * 1.3);
	stone *= 0.93 + 0.14 * spots;
	float top = smoothstep(0.55, 0.85, up.y);
	vec3 cap = mix(vec3(0.72, 0.53, 0.33), vec3(0.34, 0.36, 0.13), greenery * smoothstep(0.46, 0.62, noise(world.xz * 0.9)) * smoothstep(3.0, 4.5, world.y));
	vec3 color = mix(stone, cap, top);
	// Algae and wet stone up to the highest waves.
	float line = world.y + (spots - 0.5) * 0.5;
	color = mix(color * vec3(0.42, 0.47, 0.42), color, smoothstep(0.35, 1.05, line));
	color = mix(color, vec3(0.80, 0.74, 0.62), 0.35 * smoothstep(0.95, 1.1, line) * (1.0 - smoothstep(1.1, 1.5, line)));
	ALBEDO = color * (1.0 - 0.3 * max(-up.y, 0.0));
	EMISSION = color * 0.07 + vec3(0.006, 0.05, 0.055) * (1.0 - smoothstep(0.0, 5.0, world.y)) * (1.0 - top);
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
