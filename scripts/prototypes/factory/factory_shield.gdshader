shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// Bubble over a machine that cannot be jammed. Only the rim is strong, so the machine stays visible.
uniform vec4 tint : source_color = vec4(0.37, 0.82, 1.0, 1.0);
uniform float strength = 1.0;

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	ALBEDO = tint.rgb;
	ALPHA = clamp(0.10 + 1.1 * rim, 0.0, 0.9) * strength;
}
