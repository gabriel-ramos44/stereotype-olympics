// Cold, still lake under a bright sky. Slightly clear, so that what sinks is seen going down.
shader_type spatial;
render_mode depth_draw_opaque, specular_disabled, diffuse_lambert;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
// Green: metres inland, from -2 to 6.
uniform sampler2D ground_map : filter_linear, repeat_disable;
uniform vec2 span = vec2(36.0, 28.0);
varying vec2 place;

void vertex() {
	place = VERTEX.xz;
}

void fragment() {
	vec2 drift = TIME * vec2(0.010, 0.006);
	float a = texture(noise_map, place * 0.060 + drift).r;
	float b = texture(noise_map, place * 0.097 - drift.yx * 1.3).r;
	float fold = a + b - 1.0;
	vec3 color = mix(vec3(0.026, 0.270, 0.390), vec3(0.034, 0.325, 0.440), smoothstep(-0.22, 0.28, fold));
	color = mix(color, vec3(0.110, 0.440, 0.530), smoothstep(0.035, 0.0, abs(fold - 0.06)) * 0.4);
	float away = texture(ground_map, place / span + 0.5).g * 8.0 - 2.0;
	color = mix(color, vec3(0.140, 0.500, 0.510), smoothstep(-1.5, 0.0, away) * 0.9);
	float edge = away + (a - 0.5) * 0.35 + 0.03 * sin(TIME * 0.8 + place.x);
	color = mix(color, vec3(0.56, 0.64, 0.62), smoothstep(-0.20, -0.14, edge) * 0.8);
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(a - 0.5, 4.0, b - 0.5));
	ALBEDO = color;
	EMISSION = color * 0.2;
	// Nothing sinks near the shore, whose bed is only a grid.
	ALPHA = mix(0.86, 1.0, smoothstep(-1.95, -1.5, away));
}
