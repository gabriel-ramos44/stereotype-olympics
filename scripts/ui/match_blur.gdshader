shader_type canvas_item;
render_mode unshaded;

uniform sampler2D frame : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	// A disk filter works without screen mipmaps in Compatibility.
	vec2 radius = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0) * 0.011 * amount;
	vec3 scene = textureLod(frame, SCREEN_UV, 0.0).rgb;
	for (int i = 1; i <= 28; i++) {
		float angle = float(i) * 2.39996;
		vec2 offset = vec2(cos(angle), sin(angle)) * sqrt(float(i) / 28.0);
		scene += textureLod(frame, SCREEN_UV + radius * offset, 0.0).rgb;
	}
	COLOR = vec4(scene / 29.0, 1.0);
}
