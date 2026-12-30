shader_type spatial;
#include "res://scripts/characters/daylight.gdshaderinc"
uniform vec4 tint : source_color;
uniform bool silky;
uniform sampler2D fiber_map : filter_linear_mipmap, repeat_enable;

varying vec3 fiber;
varying float sheen;

void fragment() {
	// UV.x spans the lock. Vertex alpha offsets its grain from its neighbors.
	float phase = COLOR.a * 6.283;
	float sweep = sin(UV.y * 7.0 + phase);
	float u = UV.x + (silky ? 0.012 : 0.055) * sweep + phase;
	vec3 detail = texture(fiber_map,vec2(u*0.55,UV.y+COLOR.a)).rgb - 0.5;
	if (indoor) { detail *= .66; }
	float grain = 0.17 * detail.b;
	// The baked tangent follows the length of a lock, not its UV.x axis.
	NORMAL = normalize(NORMAL + (TANGENT*detail.r + BINORMAL*detail.g) * (silky ? 0.46 : 0.69));
	float edge = abs(UV.x);
	float gold = smoothstep(0.4, 0.85, tint.r);
	vec3 honey = mix(vec3(1.0), vec3(1.0, 0.935, 0.87), gold * (0.45 + edge * 0.55));
	float visibility = 1.0 - (COLOR.r - COLOR.g);
	AO = visibility;
	ALBEDO = tint.rgb * honey * COLOR.rrr * (0.96 + grain - 0.08 * edge - 0.11 * gold);
	ROUGHNESS = 0.46 - grain;
	SPECULAR = 0.2;

	fiber = normalize(TANGENT + NORMAL * (0.065 * sweep + 0.48 * grain));
	sheen = COLOR.r * (1.0 + 4.0 * grain) * mix(0.42, 0.38, gold);

	EMISSION = vec3(1.0, 0.85, 0.73) * 0.018;
	EMISSION += 0.35 * reflected_ground(ALBEDO, dot(NORMAL, VIEW_MATRIX[1].xyz));
	if (indoor) {
		float sky = smoothstep(-.4,.95,dot(NORMAL,VIEW_MATRIX[1].xyz));
		float edge = 1.0-max(dot(NORMAL,VIEW),0.0);
		EMISSION += vec3(.154,.103,.077)*sky*(.52+edge*edge);
	}
	EMISSION *= visibility;
}

void light() {
	float facing = max(dot(NORMAL, LIGHT), 0.0);
	vec3 half_dir = normalize(LIGHT + VIEW);
	float alignment = dot(fiber, half_dir);
	float reflection = max(0.0, 1.0 - alignment * alignment);
	float lobe = pow(reflection, indoor ? 13.0 : (silky ? 72.0 : 44.0));
	float gloss = pow(max(dot(NORMAL, half_dir), 0.0), 8.0);
	DIFFUSE_LIGHT += facing * (1.0 - 0.14 * facing) * LIGHT_COLOR * daylight_shadow(ATTENUATION, 0.48, 0.0) / PI;
	float edge = daylight_edge(NORMAL, VIEW, LIGHT, ATTENUATION);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * vec3(1.0, 0.86, 0.72) * edge * (0.04 + 0.28 * sheen);
	float glint = lobe * lobe * lobe;
	float visibility = indoor ? mix(.14, .79, ATTENUATION) : mix(0.42, 1.0, ATTENUATION);
	SPECULAR_LIGHT += LIGHT_COLOR * sheen * visibility * gloss * (0.07 + 0.27 * lobe + 0.23 * glint) / PI;
}
