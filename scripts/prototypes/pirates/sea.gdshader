// Opaque sea. Depth comes from a baked map of the bay instead of the screen, which is cheaper and never flickers.
shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://scripts/prototypes/pirates/waves.gdshaderinc"
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
// Red: depth of the bed. Green: distance to the closest rock. Both in eighths of 8 m.
uniform sampler2D bed : repeat_disable, filter_linear;
uniform float bed_size = 180.0;
uniform vec3 sun_direction = vec3(0.5, 0.6, 0.5);
// Radius of the golden ring around the big treasure. Zero hides it.
uniform float ring = 0.0;
varying vec3 world;

float noise(vec2 p) {
	return texture(noise_map, p / 32.0).r;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += wave_height(world.xz) * (1.0 - smoothstep(140.0, 300.0, length(world.xz)));
	world.y = VERTEX.y;
}

void fragment() {
	vec2 p = world.xz;
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(30.0, 120.0, away);
	vec2 baked = texture(bed, p / bed_size + 0.5).rg * 8.0;
	// Past the map there is only open sea.
	baked.r = mix(baked.r, 7.5, smoothstep(0.47, 0.497, max(abs(p.x), abs(p.y)) / bed_size));
	float depth = max(0.0, baked.r + world.y);
	vec2 drift = clock * vec2(0.34, 0.12);
	float a = noise(p * 0.62 + drift);
	float b = noise(p * 0.95 - drift.yx * 1.3);
	float chop = noise(vec2(dot(p, vec2(0.62, 0.78)), dot(p, vec2(-0.78, 0.62))) * vec2(0.7, 2.9) + vec2(0.2, -0.8) * clock);
	vec2 slope = wave_slope(p) + vec2(a - 0.5, b - 0.5) * 0.34 * near + vec2(0.15, -0.2) * (chop - 0.5) * near;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(-slope.x, 1.0, -slope.y));

	// Sand, then turquoise shallows, then deep blue.
	vec3 deep = mix(vec3(0.010, 0.20, 0.39), vec3(0.014, 0.31, 0.49), noise(p * 0.09 + drift * 0.3));
	vec3 shoal = vec3(0.02, 0.52, 0.55);
	vec3 sand = vec3(0.56, 0.57, 0.41);
	vec3 water = mix(shoal, deep, smoothstep(0.7, 5.6, depth + (a - 0.5) * 0.9));
	water = mix(sand, water, smoothstep(0.02, 1.15, depth));
	// Broad darker and lighter bands follow the swell.
	water *= 1.0 + 1.5 * dot(slope, vec2(0.5, 0.45));
	// Light net on the shallow bed.
	float net = abs(noise(p * 0.85 + drift * 0.8 + (b - 0.5)) - noise(p * 0.97 - drift * 0.6));
	water += vec3(0.16, 0.22, 0.17) * (1.0 - smoothstep(0.012, 0.085, net)) * near * mix(0.16, 1.0, 1.0 - smoothstep(1.0, 5.5, depth));

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 bounced = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float glance = max(dot(bounced, sun_direction), 0.0);
	water = mix(water, mix(vec3(0.24, 0.55, 0.80), vec3(0.95, 0.80, 0.62), pow(glance, 6.0)), fresnel * 0.5);

	// Foam: thin wind streaks, the wash on the beach and a collar around each rock.
	float torn = a * 0.55 + chop * 0.45;
	float foam = smoothstep(0.64, 0.80, torn) * smoothstep(0.58, 0.8, noise(p * 0.2 + drift * 0.2)) * smoothstep(0.35, 0.6, noise(p * 3.3)) * 0.4 * near;
	float wash = sin(depth * 5.2 + clock * 1.3 + a * 2.4);
	foam = max(foam, smoothstep(0.55, 0.95, wash) * (1.0 - smoothstep(0.15, 1.35, depth)) * smoothstep(0.3, 0.55, b) * 0.85);
	foam = max(foam, 1.0 - smoothstep(0.05, 0.13 + 0.16 * b, depth));
	float collar = baked.g + (a - 0.5) * 0.9 - 0.14 * sin(clock * 1.7 + p.x);
	foam = max(foam, 1.0 - smoothstep(0.18, 0.5, collar));
	foam = max(foam, smoothstep(0.24, 0.0, abs(collar - 1.15)) * smoothstep(0.38, 0.6, b) * 0.65);
	foam = clamp(foam, 0.0, 1.0);

	vec3 color = mix(water, vec3(0.86, 0.94, 0.94), foam);
	float glow = 0.0;
	if (ring > 0.0) {
		float off = abs(length(p) - ring + (a - 0.5) * 0.35);
		glow = (1.0 - smoothstep(0.16, 0.34, off)) + 0.3 * (1.0 - smoothstep(0.0, 1.9, off));
		glow += 0.10 * (1.0 - smoothstep(0.0, ring, length(p)));
		color = mix(color, vec3(1.0, 0.62, 0.07), clamp(glow, 0.0, 1.0));
	}
	float sparkle = pow(glance, 220.0) * 0.45 + pow(glance, 40.0) * smoothstep(0.66, 0.9, chop) * 0.22;
	ALBEDO = color * 0.5;
	EMISSION = color * 0.5 + vec3(1.0, 0.85, 0.6) * sparkle * (1.0 - foam) * near;
	ROUGHNESS = 0.5;
	SPECULAR = 0.08;
}
