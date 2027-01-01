shader_type spatial;
// Paint, baked shade and finish live in the vertices, so one material draws whole props.
uniform vec4 tint : source_color = vec4(1.0);
// Scenery is pulled towards the floor tone to stay behind the play area.
uniform float quiet : hint_range(0.0, 1.0) = 0.0;
uniform vec4 haze : source_color = vec4(0.52, 0.56, 0.60, 1.0);
varying vec3 paint;
varying vec2 finish;

void vertex() {
	paint = pow(COLOR.rgb, vec3(2.2));
	if (COLOR.a < 0.5) {
		paint *= tint.rgb;
	}
	float grey = dot(paint, vec3(0.30, 0.59, 0.11));
	paint = mix(paint, haze.rgb * (0.18 + 1.9 * grey), quiet * (1.0 - UV.y));
	finish = UV;
}

void fragment() {
	ALBEDO = paint;
	ROUGHNESS = mix(0.86, 0.38, finish.x);
	SPECULAR = mix(0.16, 0.5, finish.x);
	ALBEDO *= 1.0 - 0.6 * finish.y;
	EMISSION = paint * finish.y * 0.7;
}
