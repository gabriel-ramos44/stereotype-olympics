// Broken ice and foam floating around every plate. Neighbours hide it, so it only shows at the open edges.
shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_disabled, diffuse_lambert;
#include "res://scripts/prototypes/lake/plates.gdshaderinc"
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
varying vec2 place;
varying flat vec2 life;

void vertex() {
	vec4 state = plate_state(CUSTOM0.z);
	place = VERTEX.xz;
	// What is left of a plate spreads and thins out.
	float gone = step(2.5, state.r);
	life = vec2(gone * state.b, gone);
	VERTEX.xz = CUSTOM0.xy + (VERTEX.xz - CUSTOM0.xy) * (1.0 + gone * 0.25 * state.b);
	if (state.b > 1.3) {
		VERTEX = vec3(0.0, -50.0, 0.0);
	}
}

void fragment() {
	float torn = texture(noise_map, place * 0.34 + vec2(0.012, 0.008) * sin(TIME * 0.7)).r;
	float bits = texture(noise_map, place * 0.42 + 0.2).g;
	float away = UV.x + 0.05 * sin(TIME * 1.1 + place.x * 1.7 + place.y * 1.3);
	float solid = smoothstep(0.02, 0.07, 1.0 - away * 1.35 + (torn - 0.5) * 1.1);
	float chunk = smoothstep(0.05, 0.09, bits + (torn - 0.5) * 0.12);
	float band = solid * mix(1.0, chunk, smoothstep(0.15, 0.4, away));
	ALBEDO = mix(vec3(0.34, 0.56, 0.62), vec3(0.14, 0.42, 0.50), away);
	EMISSION = ALBEDO * 0.1;
	// It breaks into bits before it is gone, instead of leaving a net of rings.
	float rest = 1.0 - smoothstep(0.0, 0.12, life.x * 1.1 - bits * 1.2 - 0.1 * torn);
	ALPHA = band * mix(1.0, rest, life.y) * (1.0 - smoothstep(0.7, 1.2, life.x)) * 0.92;
}
