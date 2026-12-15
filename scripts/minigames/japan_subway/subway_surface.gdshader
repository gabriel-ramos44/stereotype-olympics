shader_type spatial;
uniform sampler2D surface_texture : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 base_color : source_color;
uniform float contrast = 0.18;
uniform float tiling = 2.5;
uniform float surface_roughness = 0.9;
uniform bool triplanar = false;
uniform vec3 texture_stretch = vec3(1.0);
uniform float metal_amount = 0.0;
varying vec3 world_position;
varying vec3 world_normal;
void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 p = world_position * tiling * texture_stretch;
	float detail;
	if (triplanar) {
		vec3 weights = pow(abs(normalize(world_normal)), vec3(4.0));
		weights /= max(dot(weights, vec3(1.0)), 0.001);
		detail = dot(texture(surface_texture, p.yz).rgb, vec3(0.333333)) * weights.x
			+ dot(texture(surface_texture, p.xz).rgb, vec3(0.333333)) * weights.y
			+ dot(texture(surface_texture, p.xy).rgb, vec3(0.333333)) * weights.z;
	} else {
		detail = texture(surface_texture, p.xz).r;
	}
	ALBEDO = base_color.rgb * (1.0 + (detail - 0.5) * contrast);
	ROUGHNESS = clamp(surface_roughness + (detail - 0.5) * 0.04, 0.0, 1.0);
	METALLIC = metal_amount;
}
