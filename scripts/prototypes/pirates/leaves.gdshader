// Dry canopy of the local trees, without wind.
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaf_mask : source_color;

void fragment() {
	vec4 leaf = texture(leaf_mask, UV);
	ALBEDO = mix(vec3(0.13, 0.17, 0.055), vec3(0.45, 0.45, 0.17), smoothstep(0.11, 0.87, leaf.r));
	EMISSION = ALBEDO * 0.12;
	ROUGHNESS = 0.94;
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
}
