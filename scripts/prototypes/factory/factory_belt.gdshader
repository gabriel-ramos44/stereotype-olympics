shader_type spatial;
// Rubber belt. Travel follows the parts, so nothing slides on it.
uniform float travel = 0.0;
uniform vec4 rubber : source_color = vec4(0.27, 0.32, 0.41, 1.0);
varying vec2 place;

void vertex() {
	place = VERTEX.xz;
}

void fragment() {
	float aa = fwidth(place.x);
	float along = place.x + travel;
	float cleat = abs(fract(along / 0.375) - 0.5) * 0.375;
	float rib = 1.0 - smoothstep(0.014, 0.022 + aa, cleat);
	float side = smoothstep(0.20, 0.30, abs(place.y));
	vec3 color = rubber.rgb * (1.0 + 0.75 * rib);
	// Arrows that show the way it runs.
	float arrow = abs(fract((along + abs(place.y) * -0.8) / 0.75) - 0.5) * 0.75;
	color = mix(color, rubber.rgb * 2.1, (1.0 - smoothstep(0.03, 0.035 + aa, arrow)) * step(abs(place.y), 0.13));
	ALBEDO = color * (1.0 - 0.45 * side);
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
}
