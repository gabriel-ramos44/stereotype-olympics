// Low golden curtain that marks where the big treasure pays.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	float up = 1.0 - UV.y;
	ALBEDO = vec3(1.0, 0.70, 0.16);
	ALPHA = pow(1.0 - up, 2.0) * 0.5 * smoothstep(0.0, 0.08, 1.0 - up);
}
