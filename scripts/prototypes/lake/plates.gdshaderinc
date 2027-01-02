// State of every plate, one texel each. Red: 0 firm, 1 wet, 2 loose, 3 melted, 4 sunk with its piece.
// Green: melting step, from 0 to 2. Blue: when it went down, read as seconds since then. Alpha: on the way of the bear.
uniform sampler2D plates_map : filter_nearest, repeat_disable;
uniform float clock = 0.0;

vec4 plate_state(float index) {
	vec4 state = texelFetch(plates_map, ivec2(int(index + 0.5), 0), 0);
	state.b = state.r > 2.5 ? clock - state.b : 0.0;
	return state;
}

float chance(vec2 p) {
	return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5);
}
