shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 crease_range = vec2(3.2,5.35);
uniform vec2 blur_range = vec2(5.4,10.0);
uniform float blur_size = 0.0058;
uniform int blur_taps = 12;
// Share of the blur kept at ground level. It grows to full at the crowd.
uniform float ground_blur = 1.0;
// Keep the foreground colours out of a strong background blur.
uniform bool clean_edges = false;
// Smear of a fast camera turn, in screen widths and heights.
uniform vec2 sweep = vec2(0.0);
uniform sampler2D depth : hint_depth_texture, repeat_disable, filter_nearest;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// A distant background must still cancel the foreground slope at a silhouette.
float horizon(vec2 uv, float center, float span, mat4 inverse_projection) {
	float z = textureLod(depth, uv, 0.0).r;
	float ndc = mix(CLIP_SPACE_FAR, 1.0, z);
	float distance_to_camera = 1.0 / (inverse_projection[2].w * ndc + inverse_projection[3].w);
	float delta = center - distance_to_camera;
	return delta * inversesqrt(delta * delta + span * span)
		* (1.0 - smoothstep(0.13, 0.34, delta));
}

void fragment() {
	float z = textureLod(depth, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, z), 1.0);
	// The back runner is just under five metres from the title camera.
	float center = -view.z / view.w;
	float far_field = smoothstep(blur_range.x, blur_range.y, center);
	if (ground_blur < 1.0) {
		float level = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).y;
		far_field *= mix(ground_blur, 1.0, smoothstep(0.0, 1.7, level));
	}
	vec3 scene = textureLod(frame, SCREEN_UV, 0.0).rgb;
	if (center > crease_range.x && center < crease_range.y) {
		// Opposite samples cancel on sloping surfaces. Keep the radius in world units.
		vec2 scale = vec2(PROJECTION_MATRIX[0].x, PROJECTION_MATRIX[1].y) * (0.5 / center);
		float contact = 0.0;
		for (int i = 0; i < 6; i++) {
			float angle = float(i) * 1.19998;
			float span = 0.007 + float(i) * 0.006;
			vec2 offset = vec2(cos(angle), sin(angle)) * span * scale;
			float a = horizon(SCREEN_UV + offset, center, span, INV_PROJECTION_MATRIX);
			float b = horizon(SCREEN_UV - offset, center, span, INV_PROJECTION_MATRIX);
			contact += max(a + b - 0.08, 0.0);
		}
		// Tighten creases around sleeves, hands, bent knees and shoe uppers
		// using the same depth taps. Keep the original response above the torso.
		float height = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).y;
		float lower = 1.0 - smoothstep(0.72, 0.94, height);
		scene *= 1.0 - min(contact * (0.069 + 0.05 * lower), 0.30 + 0.10 * lower);
	}
	bool sweeping = dot(sweep, sweep) > 0.000001;
	if (far_field > 0.01 || sweeping) {
		int taps = sweeping ? 28 : blur_taps;
		float grain = sweeping ? fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5 : 0.0;
		float total = 1.0;
		// Explicit disk filter also works without screen mipmaps in Compatibility.
		vec2 radius = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0) * blur_size * far_field;
		for (int i = 1; i <= taps; i++) {
			float angle = float(i) * 2.39996;
			vec2 offset = vec2(cos(angle), sin(angle)) * sqrt(float(i) / float(taps));
			vec2 at = SCREEN_UV + radius * offset;
			if (sweeping) {
				at += sweep * ((float(i) + grain) / float(taps) - 0.5);
			}
			float weight = 1.0;
			if (clean_edges && !sweeping) {
				vec4 tap = INV_PROJECTION_MATRIX * vec4(at * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, textureLod(depth, at, 0.0).r), 1.0);
				weight = step(blur_range.x, -tap.z / tap.w);
			}
			scene += textureLod(frame, at, 0.0).rgb * weight;
			total += weight;
		}
		scene /= total;
	}
	// Compress the bright end before grading. Scale RGB together to retain hue.
	float peak = max(scene.r,max(scene.g,scene.b));
	float shoulder = max(peak - 0.78,0.0);
	scene *= 1.0 - shoulder * shoulder * 1.2;
	scene += vec3(0.014,0.008,0.006);
	ALBEDO = scene;
}
