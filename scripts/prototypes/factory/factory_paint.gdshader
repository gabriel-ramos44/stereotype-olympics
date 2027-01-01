shader_type spatial;
render_mode depth_draw_never, shadows_disabled;
// Lanes, bays and arrows on the floor, worn through to the concrete.
uniform sampler2D grain_map : source_color, filter_linear_mipmap, repeat_enable;
varying vec2 ground;
varying vec3 paint;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	paint = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	float grain = texture(grain_map, ground * 0.17).r;
	float wash = textureLod(grain_map, ground * 0.06, 4.0).r;
	ALBEDO = paint;
	ALPHA = 0.66 - 0.5 * smoothstep(0.34, 0.60, grain * 0.8 + wash * 0.5);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
