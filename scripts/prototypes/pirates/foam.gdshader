// Torn round patch of foam for wakes and splashes, laid on the waves. The particle colour fades it.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
#include "res://scripts/prototypes/pirates/waves.gdshaderinc"
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
varying vec2 place;

void vertex() {
	// The angle of each particle never changes, so it also picks its piece of the noise.
	place = vec2(INSTANCE_CUSTOM.x * 0.71, INSTANCE_CUSTOM.x * 1.37);
	VERTEX.y = wave_height(VERTEX.xz) + 0.1;
}

void fragment() {
	float from = length(UV - 0.5) * 2.0;
	float torn = texture(noise_map, UV * 0.15 + place).r;
	float body = 1.0 - smoothstep(0.6, 0.85, from + (torn - 0.5) * 0.9);
	// Small holes, more of them towards the edge.
	float fine = texture(noise_map, UV * 0.55 + place.yx).r;
	body *= smoothstep(0.42, 0.56, fine + 0.62 * (1.0 - from));
	// Never reaches the border of the patch, which would show as a straight cut.
	body *= 1.0 - smoothstep(0.8, 1.0, from);
	ALBEDO = vec3(0.86, 0.95, 0.95);
	// Patches break up as they fade, instead of turning into grey glass.
	ALPHA = body * smoothstep(0.0, 0.25, COLOR.a - torn * 0.75) * 0.85;
}
