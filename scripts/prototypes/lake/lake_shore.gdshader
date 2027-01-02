// The beach: warm sand at the water, then trodden snow. Duller than the island on purpose.
shader_type spatial;
render_mode specular_disabled, diffuse_lambert;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
// Red: how open the ground is under the props. Green: metres inland, from -2 to 6. Blue: smooth ice.
uniform sampler2D ground_map : filter_linear, repeat_disable;
uniform vec2 span = vec2(36.0, 28.0);
varying vec2 place;

void vertex() {
	place = VERTEX.xz;
}

void fragment() {
	vec3 baked = texture(ground_map, place / span + 0.5).rgb;
	float away = baked.g * 8.0 - 2.0;
	vec2 broad = texture(noise_map, place * 0.08).rg;
	float clouds = broad.r;
	float grain = texture(noise_map, place * 0.6).b;
	vec3 sand = mix(vec3(0.69, 0.530, 0.320), vec3(0.78, 0.625, 0.405), clouds) * (0.90 + 0.20 * grain);
	sand = mix(sand * vec3(0.52, 0.56, 0.62), sand, smoothstep(0.05, 0.28, away + (clouds - 0.5) * 0.3));
	vec3 snow = mix(vec3(0.60, 0.615, 0.615), vec3(0.65, 0.645, 0.620), smoothstep(0.3, 0.7, clouds)) * (0.94 + 0.12 * grain);
	snow *= 1.0 - 0.05 * smoothstep(0.16, 0.02, broad.g);
	float cover = smoothstep(0.0, 0.07, away - 1.25 + (clouds - 0.5) * 2.2 + (grain - 0.5) * 0.25);
	vec3 color = mix(sand, snow, cover);
	vec3 clear = mix(vec3(0.30, 0.44, 0.50), vec3(0.37, 0.50, 0.55), clouds);
	clear = mix(clear, vec3(0.48, 0.57, 0.60), smoothstep(0.05, 0.0, broad.g) * 0.6);
	color = mix(color, clear, smoothstep(0.35, 0.6, baked.b + (grain - 0.5) * 0.3));
	color *= mix(vec3(0.50, 0.57, 0.68), vec3(1.0), baked.r);
	ALBEDO = color;
}
