shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tone : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float tile_metres = 2.0;
uniform bool paving = true;
uniform bool sidewalk = false;
varying vec2 ground_uv;
void vertex() {
	ground_uv = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz / tile_metres;
}
void fragment() {
	// Broad, quiet surfaces match the other minigames. Imported maps contribute
	// only a blurred hint of variation, never their cracks, grit or PBR relief.
	vec3 soft = textureLod(albedo_map, ground_uv * 0.35, 5.0).rgb;
	float hint = dot(soft, vec3(0.299, 0.587, 0.114));
	vec3 color = tone.rgb * (0.985 + hint * 0.03);
	if (paving) {
		vec2 slab = ground_uv;
		if (sidewalk) {
			slab.x = slab.x * 0.55 + mod(floor(slab.y), 2.0) * 0.5;
		}
		vec2 cell = floor(slab);
		vec2 edge = min(fract(slab), 1.0 - fract(slab));
		float distance_to_edge = min(edge.x, edge.y);
		float aa = max(fwidth(ground_uv.x), fwidth(ground_uv.y));
		float joint = 1.0 - smoothstep(0.009, 0.009 + aa, distance_to_edge);
		float variation = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
		color *= 0.98 + variation * 0.04;
		color = mix(color, tone.rgb * 0.86, joint * (sidewalk ? 0.43 : 0.7));
	}
	ALBEDO = color;
	ROUGHNESS = 0.88;
	SPECULAR = 0.15;
}
