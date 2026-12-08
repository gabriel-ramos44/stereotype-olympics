shader_type spatial;
uniform sampler2D skin_texture : source_color, filter_nearest, repeat_disable;
uniform sampler2D expression_atlas : source_color, filter_linear, repeat_disable;
uniform int expression_frame = 0;
// Pixel-space region in the original 1024 x 1024 skin; keep clothing and moustache intact.
uniform vec4 face_rect = vec4(271.0, 205.0, 100.0, 32.0);

void fragment() {
	vec3 color = texture(skin_texture, UV).rgb;
	vec2 pixel = UV * vec2(textureSize(skin_texture, 0));
	vec2 face = (pixel - face_rect.xy) / face_rect.zw;
	if (expression_frame > 0 && all(greaterThanEqual(face, vec2(0.0))) && all(lessThanEqual(face, vec2(1.0)))) {
		vec2 local = pixel - face_rect.xy;
		float left_eye = length((local - vec2(17.0, 15.0)) / vec2(12.0, 13.0));
		float right_eye = length((local - vec2(83.0, 15.0)) / vec2(12.0, 13.0));
		// Sample adjacent skin only inside the two eye footprints, removing the painted pupils.
		if (min(left_eye, right_eye) < 1.0) {
			float towards_nose = left_eye < right_eye ? 22.0 : -22.0;
			color = texture(skin_texture, UV + vec2(towards_nose / 1024.0, 0.0)).rgb;
		}
		vec4 expression = texture(expression_atlas, vec2((face.x + float(expression_frame)) / 3.0, face.y));
		color = mix(color, expression.rgb, expression.a);
	}
	ALBEDO = color;
	ROUGHNESS = 0.92;
}
