// Prototype sea. The waves repeat bay.gd, so boats sit on the surface that is drawn.
shader_type spatial;
render_mode specular_schlick_ggx;
uniform float clock = 0.0;
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float a = at.x * 0.21 + at.y * 0.09 + clock * 1.1;
	float b = at.y * 0.31 - at.x * 0.12 + clock * 1.5;
	VERTEX.y += 0.28 * sin(a) + 0.18 * sin(b);
	vec2 slope = 0.28 * cos(a) * vec2(0.21, 0.09) + 0.18 * cos(b) * vec2(-0.12, 0.31);
	NORMAL = normalize(vec3(-slope.x, 1.0, -slope.y));
}

void fragment() {
	// Small moving streaks give a reading of speed on a plain surface.
	float streak = sin(at.x * 1.3 + 2.0 * sin(at.y * 0.55 + clock * 0.6)) * sin(at.y * 1.7 + 2.0 * sin(at.x * 0.43 - clock * 0.5));
	float far = smoothstep(90.0, 25.0, length(VERTEX));
	ALBEDO = mix(vec3(0.02, 0.33, 0.47), vec3(0.10, 0.55, 0.62), 0.5 + 0.5 * streak * far);
	ALBEDO += vec3(0.35) * smoothstep(0.86, 0.97, streak) * far;
	ROUGHNESS = 0.35;
	SPECULAR = 0.3;
}
