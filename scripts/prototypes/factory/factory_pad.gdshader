shader_type spatial;
// Floor of a station: worn epoxy in the player colour with a strong border.
uniform sampler2D grain_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D shade_map : filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
// Red border while the machine is jammed.
uniform float alarm : hint_range(0.0, 1.0) = 0.0;
uniform vec2 size = vec2(4.5, 4.0);
uniform vec4 base : source_color = vec4(0.66, 0.69, 0.71, 1.0);
varying vec2 place;

void vertex() {
	place = VERTEX.xz;
}

void fragment() {
	float aa = max(fwidth(place.x), fwidth(place.y)) * 0.75;
	vec2 edge = size * 0.5 - abs(place);
	float rim = min(edge.x, edge.y);
	float grain = texture(grain_map, place * 0.19 + tint.rg).r;
	float wash = textureLod(grain_map, place * 0.07 + tint.gb, 4.0).r;
	float worn = smoothstep(0.38, 0.62, grain * 0.8 + wash * 0.55);
	vec3 color = mix(tint.rgb, base.rgb, 0.52);
	// Anti-slip lanes across the floor.
	float lane = abs(fract((place.x + place.y) * 1.1) - 0.5);
	color *= 1.0 + 0.055 * smoothstep(0.24, 0.27, lane);
	color = mix(color, base.rgb * 0.92, worn * 0.55);
	float border = smoothstep(0.14 - aa, 0.14 + aa, rim) * (1.0 - smoothstep(0.34 - aa, 0.34 + aa, rim));
	color = mix(color, tint.rgb * 0.95, border * (0.95 - 0.5 * worn));
	color = mix(color, vec3(0.95, 0.06, 0.03), smoothstep(0.50 + aa, 0.50 - aa, rim) * alarm);
	color *= 0.93 + grain * 0.22;
	float open = texture(shade_map, place / size + 0.5).r;
	color *= mix(vec3(0.36, 0.40, 0.52), vec3(1.0), open);
	ALBEDO = color;
	ROUGHNESS = 0.78;
	SPECULAR = 0.2;
}
