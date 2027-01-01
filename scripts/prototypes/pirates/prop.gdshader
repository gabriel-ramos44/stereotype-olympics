// Everything hand-built: boats, houses, piers, chests. One material, many colours, so it batches.
// COLOR: surface colour. UV: along and across the piece, in metres. UV2.x: 0 plain, 1 wood, 2 metal, 3 gold. UV2.y times the alpha of the colour: 1 takes the boat paint.
shader_type spatial;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform vec3 paint : source_color = vec3(1.0);
uniform vec3 under : source_color = vec3(0.42, 0.27, 0.17);
// Sets how the sea lights what is just above it.
uniform float sea_light = 1.0;
// Sand dust at the foot of things that stand on land.
uniform float dust = 0.0;
// Size of the stains. Houses and ships need larger ones than boats.
uniform float stain = 0.11;
varying vec3 tint;
varying vec2 finish;

void vertex() {
	tint = pow(COLOR.rgb, vec3(2.2));
	finish = vec2(UV2.x, UV2.y * COLOR.a);
}

float noise(vec2 p) {
	return texture(noise_map, p).r;
}

void fragment() {
	vec3 color = tint;
	float wood = step(0.5, finish.x) * step(finish.x, 1.5);
	float metal = step(1.5, finish.x) * step(finish.x, 2.5);
	float gold = step(2.5, finish.x);
	float coarse = noise(UV * stain);
	float grain = noise(vec2(UV.x * 0.05, UV.y * 0.95));
	if (finish.y > 0.5) {
		color *= paint;
		// Worn paint: long scratches and a few chips that show the timber.
		float worn = smoothstep(0.70, 0.76, noise(vec2(UV.x * 0.09, UV.y * 0.42)) * 0.62 + noise(UV * 0.33 + 0.4) * 0.38);
		color = mix(color, under, worn * 0.72);
		color *= 0.94 + 0.12 * coarse;
	}
	color *= mix(1.0, 0.80 + 0.40 * grain, wood);
	color *= mix(1.0, 0.90 + 0.2 * coarse, 1.0 - wood);
	// Rust runs down the plates.
	float rust = noise(vec2(UV.x * 0.9, UV.y * 0.06) * (stain * 9.0)) * 0.6 + coarse * 0.4;
	color = mix(color, vec3(0.30, 0.11, 0.045), metal * 0.5 * smoothstep(0.52, 0.78, rust));
	color = mix(color, vec3(0.60, 0.44, 0.28), dust * 0.12 * smoothstep(0.7, 0.2, coarse));
	vec3 up = mat3(INV_VIEW_MATRIX) * NORMAL;
	ALBEDO = color * (1.0 - 0.10 * max(-up.y, 0.0));
	EMISSION = color * (0.05 + 0.22 * gold) + vec3(0.006, 0.045, 0.05) * sea_light * (1.0 - max(up.y, 0.0));
	ROUGHNESS = mix(0.86, 0.45, max(metal, gold));
	SPECULAR = mix(0.15, 0.6, gold);
}
