shader_type spatial;
// Worn concrete. The play circle is sealed and lighter; the hall around it is darker.
uniform sampler2D grain_map : source_color, filter_linear_mipmap, repeat_enable;
// Red: how open the floor is under the props. Green: warm light pools.
uniform sampler2D ground_map : filter_linear, repeat_disable;
uniform vec2 span = vec2(48.0, 36.0);
uniform vec4 sealed : source_color = vec4(0.66, 0.655, 0.635, 1.0);
uniform vec4 hall : source_color = vec4(0.50, 0.505, 0.515, 1.0);
uniform vec4 yellow : source_color = vec4(0.96, 0.69, 0.22, 1.0);
uniform vec4 ink : source_color = vec4(0.17, 0.23, 0.32, 1.0);
uniform float rail = 6.85;
uniform float platform = 1.6;
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

float band(float value, float from, float to, float aa) {
	return smoothstep(from - aa, from + aa, value) * (1.0 - smoothstep(to - aa, to + aa, value));
}

void fragment() {
	float aa = max(fwidth(ground.x), fwidth(ground.y)) * 0.75;
	float reach = length(ground);
	float grain = texture(grain_map, ground * 0.16).r;
	float wash = textureLod(grain_map, ground * 0.043 + 0.31, 5.0).r;
	float stain = textureLod(grain_map, ground.yx * 0.021 + 0.7, 4.0).r;
	float inside = 1.0 - smoothstep(rail - 0.02, rail + 0.02, reach);
	vec3 color = mix(hall.rgb, sealed.rgb, inside);
	// Cast slabs with saw cuts, and a tone of their own.
	vec2 size = vec2(3.4, 3.4);
	vec2 slab = ground / size + 0.5;
	vec2 cell = floor(slab);
	float tone = fract(sin(dot(cell, vec2(12.99, 78.23))) * 43758.5);
	vec2 edge = (0.5 - abs(fract(slab) - 0.5)) * size;
	float seam = 1.0 - smoothstep(0.012, 0.026 + aa, min(edge.x, edge.y));
	color *= 1.0 + (tone - 0.5) * mix(0.10, 0.04, inside);
	color *= 1.0 - seam * mix(0.26, 0.13, inside);
	color *= 0.90 + grain * 0.34 + (wash - 0.3) * 0.5;
	// Traffic polishes a ring where everyone runs.
	color *= 1.0 + 0.05 * band(reach, platform + 1.4, rail - 1.2, 0.9) * inside;
	color = mix(color, color * vec3(0.84, 0.82, 0.80), smoothstep(0.30, 0.42, stain) * (1.0 - inside * 0.7));
	// Paint wears where the grain is high.
	float worn = 0.90 - 0.42 * smoothstep(0.34, 0.60, grain + (wash - 0.3) * 0.8);
	float ring = band(reach, platform + 0.62, platform + 0.80, aa);
	color = mix(color, yellow.rgb, ring * worn);
	color = mix(color, sealed.rgb * 1.28, band(reach, rail - 0.50, rail - 0.42, aa) * worn * 0.75);
	// Landing mark below the crane.
	float angle = atan(ground.x, ground.y);
	float teeth = smoothstep(-0.06, 0.06, sin(angle * 16.0));
	float mark = band(reach, platform - 0.24, platform, aa);
	color = mix(color, mix(ink.rgb, yellow.rgb, teeth), mark * worn);
	color = mix(color, color * 0.82, 1.0 - smoothstep(platform - 0.26, platform - 0.22, reach));
	vec2 turned = vec2(ground.x + ground.y, ground.x - ground.y) * 0.7071;
	float arms = max(band(turned.x, -0.10, 0.10, aa) * step(abs(turned.y), 0.95), band(turned.y, -0.10, 0.10, aa) * step(abs(turned.x), 0.95));
	color = mix(color, yellow.rgb, arms * worn * 0.9);
	vec2 baked = texture(ground_map, ground / span + 0.5).rg;
	color *= mix(vec3(0.34, 0.39, 0.50), vec3(1.0), baked.r);
	color *= 1.0 + vec3(0.95, 0.60, 0.16) * baked.g;
	ALBEDO = color;
	ROUGHNESS = 0.9 - 0.10 * inside;
	SPECULAR = 0.14;
}
