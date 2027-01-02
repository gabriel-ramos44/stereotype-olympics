shader_type spatial;
// Paint, baked shade and finish live in the vertices, so one material draws whole props.
// Scenery is pulled towards the cold air to stay behind the play area.
uniform float quiet : hint_range(0.0, 1.0) = 0.0;
uniform vec4 haze : source_color = vec4(0.72, 0.76, 0.78, 1.0);
varying vec3 paint;
varying vec2 finish;

void vertex() {
	paint = pow(COLOR.rgb, vec3(2.2));
	float grey = dot(paint, vec3(0.30, 0.59, 0.11));
	paint = mix(paint, haze.rgb * (0.12 + 1.35 * grey), quiet) * (1.0 + 0.3 * quiet);
	finish = UV;
}

void fragment() {
	ALBEDO = paint * (1.0 - 0.6 * finish.y);
	ROUGHNESS = mix(0.88, 0.25, finish.x);
	SPECULAR = mix(0.12, 0.5, finish.x);
	EMISSION = paint * (0.05 + 0.5 * quiet + finish.y * 0.7);
}
