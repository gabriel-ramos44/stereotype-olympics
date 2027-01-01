// Same waves as Bay.height(), so boats, chests and buoys sit on the surface that is drawn.
uniform float clock = 0.0;
uniform float radius = 66.0;

float wave_height(vec2 p) {
	float calm = mix(1.0, 0.3, smoothstep(radius - 16.0, radius, length(p)));
	return calm * (0.28 * sin(p.x * 0.21 + p.y * 0.09 + clock * 1.1) + 0.18 * sin(p.y * 0.31 - p.x * 0.12 + clock * 1.5));
}

vec2 wave_slope(vec2 p) {
	float calm = mix(1.0, 0.3, smoothstep(radius - 16.0, radius, length(p)));
	return calm * (0.28 * cos(p.x * 0.21 + p.y * 0.09 + clock * 1.1) * vec2(0.21, 0.09) + 0.18 * cos(p.y * 0.31 - p.x * 0.12 + clock * 1.5) * vec2(-0.12, 0.31));
}
