uniform float body_exposure = 1.0;
#ifdef STADIUM_PORTRAIT
uniform sampler2D skin_texture : source_color, filter_linear, repeat_disable;
uniform sampler2D clothing_texture : source_color, filter_linear, repeat_disable;
#else
uniform sampler2D skin_texture : source_color, filter_nearest, repeat_disable;
uniform sampler2D clothing_texture : source_color, filter_nearest, repeat_disable;
#endif
uniform bool use_clothing = false;
uniform sampler2D clean_face_texture : source_color, filter_linear, repeat_disable;
uniform sampler2D expression_atlas : source_color, filter_linear, repeat_disable;
uniform sampler2D mouth_atlas : source_color, filter_linear, repeat_disable;
uniform bool use_mouth_atlas = false;
uniform int mouth_frame = 0;
uniform float mouth_columns = 6.0;
uniform int expression_frame = 0;
uniform float atlas_columns = 4.0;
uniform vec4 face_rect = vec4(0.2490234375, 0.177734375, 0.12890625, 0.1015625);
vec3 appearance_color(vec2 uv, out float cloth, out float features) {
	vec3 color = texture(skin_texture, uv).rgb;
	cloth = 0.0;
	features = 0.0;
	// Shared UV convention: generated outfit padding must never cover head/hands.
	bool head = uv.x < 0.625 && uv.y < 0.477;
	bool hands = (uv.x >= 0.805 && uv.y >= 0.13 && uv.y < 0.745)
		|| (uv.x >= 0.60 && uv.y >= 0.512 && uv.y < 0.745);
	if (use_clothing && !head && !hands) {
		vec4 clothing = texture(clothing_texture, uv);
		cloth = clothing.a;
		color = mix(color, clothing.rgb, clothing.a);
	}
	vec2 face = (uv - face_rect.xy) / face_rect.zw;
	if (all(greaterThanEqual(face, vec2(0.0))) && all(lessThanEqual(face, vec2(1.0)))) {
		vec2 edge = min(face, vec2(1.0) - face) * face_rect.zw;
		float mask = smoothstep(0.0, 0.004, min(edge.x, edge.y));
		color = mix(color, texture(clean_face_texture, uv).rgb, mask);
		if (use_mouth_atlas) {
			vec4 mouth = texture(mouth_atlas, vec2((face.x + float(mouth_frame)) / mouth_columns, face.y));
			color = mix(color, mouth.rgb, mouth.a * mask);
		}
		vec4 drawing = texture(expression_atlas, vec2((face.x + float(expression_frame)) / atlas_columns, face.y));
		color = mix(color, drawing.rgb, drawing.a * mask);
		features = drawing.a * mask;
	}
	return color;
}
