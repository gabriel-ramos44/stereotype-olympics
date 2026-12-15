shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D runner_mask : filter_linear, repeat_disable;
uniform vec4 ring_color : source_color;
void fragment() {
	float silhouette = texture(runner_mask, SCREEN_UV).a;
	ALBEDO = ring_color.rgb;
	ALPHA = ring_color.a * (1.0 - smoothstep(0.05, 0.5, silhouette));
}
