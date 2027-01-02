// The whole island in one mesh. Each plate moves and changes by its texel in the state map.
// UV.x: from the rim to the middle. UV.y: how far down the side. CUSTOM0: middle of the plate and its number.
shader_type spatial;
render_mode specular_disabled, diffuse_lambert;
#include "res://scripts/prototypes/lake/plates.gdshaderinc"
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
// Direction of the announced run of the bear.
uniform vec2 way = vec2(1.0, 0.0);
varying vec2 place;
varying vec2 off;
varying vec3 up;
varying flat vec4 state;
varying flat float tone;

void vertex() {
	state = plate_state(CUSTOM0.z);
	tone = chance(CUSTOM0.xy);
	place = VERTEX.xz;
	off = VERTEX.xz - CUSTOM0.xy;
	up = NORMAL;
	vec2 arm = off;
	float lift = 0.0;
	vec2 lean = vec2(0.0);
	if (state.r > 2.5) {
		float t = state.b;
		float cut = step(3.5, state.r);
		arm *= 1.0 - mix(0.5, 0.06, cut) * smoothstep(0.0, 0.6, t);
		lift = -mix(0.12 + 2.2 * t * t, 0.1 + 0.25 * t + 2.0 * t * t, cut);
		lean = (vec2(tone, chance(CUSTOM0.yx)) - 0.5) * 1.5 * cut * smoothstep(0.0, 0.7, t);
	} else if (state.r > 1.5) {
		lift = -0.07 + 0.035 * sin(clock * 38.0 + tone * 40.0);
		lean = vec2(0.05 * sin(clock * 31.0 + tone * 20.0), 0.04 * cos(clock * 27.0));
	} else if (state.r > 0.5) {
		float part = state.g / 3.0;
		arm *= 1.0 - 0.07 * part;
		lift = -0.09 * part;
	}
	VERTEX.xz = CUSTOM0.xy + arm;
	VERTEX.y += lift + dot(arm, lean);
	// Gone plates collapse into nothing.
	if (state.b > 1.3) {
		VERTEX = vec3(0.0, -50.0, 0.0);
	}
}

// Metres to the nearest of the cracks that run from the middle of the plate to its rim.
float crack_from_middle(float arms, float bend) {
	float turn = atan(off.y, off.x) + tone * 6.28 + bend;
	return abs(fract(turn * arms / 6.2832) - 0.5) * 6.2832 / arms * max(length(off), 0.06);
}

float oval(vec2 p, vec2 at, vec2 size) {
	return (length((p - at) / size) - 1.0) * min(size.x, size.y);
}

float paw(vec2 p) {
	p.y = abs(p.y);
	float shape = oval(p, vec2(-0.13, 0.0), vec2(0.17, 0.24));
	shape = min(shape, oval(p, vec2(0.05, 0.29), vec2(0.11, 0.085)));
	return min(shape, oval(p, vec2(0.18, 0.11), vec2(0.12, 0.085)));
}

void fragment() {
	vec2 broad = texture(noise_map, place * 0.09 + 0.37).rg;
	float clouds = broad.r;
	float crack = broad.g;
	float grain = texture(noise_map, place * 0.55).b;
	float rim = UV.x;
	float top = smoothstep(0.35, 0.8, up.y);
	// Wind-packed snow over blue ice.
	float snow = smoothstep(0.30, 0.64, clouds + (grain - 0.5) * 0.24 + (tone - 0.5) * 0.22 + 0.06);
	vec3 color = mix(vec3(0.525, 0.595, 0.630), vec3(0.575, 0.620, 0.635), snow);
	color *= 0.96 + 0.08 * tone;
	color *= 0.94 + 0.12 * grain;
	color = mix(color, vec3(0.58, 0.66, 0.70), (1.0 - smoothstep(0.0, 0.05, crack)) * (1.0 - snow) * 0.35);
	color = mix(color, vec3(0.64, 0.68, 0.69), 1.0 - smoothstep(0.02, 0.17, rim + (grain - 0.5) * 0.10));
	float glow = 0.04;
	float part = state.r > 0.5 && state.r < 1.5 ? state.g : (abs(state.r - 3.0) < 0.5 ? 2.0 : -1.0);
	if (part >= 0.0) {
		// One puddle: small, then over the whole plate with cracks, and then the same cracks open and show the lake.
		float wave = rim + (clouds - 0.5) * 0.35;
		float edge = part < 0.5 ? 0.50 : 0.10;
		float pool = smoothstep(edge - 0.02, edge + 0.02, wave);
		float seam = crack_from_middle(4.0, (clouds - 0.5) * 1.3);
		vec3 wet = part < 0.5 ? vec3(0.17, 0.52, 0.66) : vec3(0.075, 0.41, 0.60);
		color = mix(mix(color, vec3(0.36, 0.56, 0.64), 0.75), wet, pool);
		color = mix(color, vec3(0.60, 0.74, 0.78), smoothstep(0.05, 0.02, abs(wave - edge)));
		if (part > 1.5) {
			// Thin pieces that let the water through.
			vec3 thin = mix(vec3(0.17, 0.47, 0.60), vec3(0.28, 0.56, 0.66), smoothstep(0.10, 0.35, seam));
			float open = 0.045 + 0.07 * (1.0 - rim);
			color = mix(vec3(0.60, 0.74, 0.78), thin, smoothstep(open + 0.030, open + 0.050, seam));
			color = mix(vec3(0.030, 0.275, 0.385), color, smoothstep(open - 0.008, open + 0.008, seam));
		} else if (part > 0.5) {
			color = mix(vec3(0.60, 0.74, 0.78), color, smoothstep(0.018, 0.034, seam));
		}
		glow = 0.08;
	} else if (state.r > 1.5) {
		// The same ice, sodden: split from the middle outwards, awash at the rim, which blinks.
		float split = crack_from_middle(3.0, (clouds - 0.5) * 2.0);
		color *= vec3(0.56, 0.70, 0.80);
		float wash = rim + (clouds - 0.5) * 0.5 - 0.34 - 0.10 * sin(clock * 5.0 + tone * 6.28);
		color = mix(mix(color, vec3(0.06, 0.32, 0.43), 0.72), color, smoothstep(-0.03, 0.03, wash));
		color = mix(color, vec3(0.46, 0.60, 0.67), smoothstep(0.045, 0.015, abs(wash)) * 0.45);
		color = mix(vec3(0.50, 0.63, 0.70), color, smoothstep(0.045, 0.065, split));
		color = mix(vec3(0.030, 0.200, 0.290), color, smoothstep(0.022, 0.034, split));
		float blink = 0.5 + 0.5 * sin(clock * 14.0);
		float border = 1.0 - smoothstep(0.10, 0.15, rim);
		color = mix(color, vec3(0.66, 0.72, 0.75), border * (0.25 + 0.75 * blink));
	} else if (state.a > 0.5) {
		// Big paw prints show where the bear will run, and to which side.
		vec2 p = vec2(dot(off, way), dot(off, vec2(-way.y, way.x)));
		float beat = 0.5 + 0.5 * sin(clock * 9.0);
		vec3 amber = mix(vec3(0.78, 0.36, 0.05), vec3(0.92, 0.50, 0.10), beat) * (0.88 + 0.24 * grain);
		float print = 1.0 - smoothstep(0.0, 0.018, paw(p / 1.25));
		color = mix(color, amber, smoothstep(0.05, 0.10, rim));
		color = mix(color, vec3(0.10, 0.035, 0.02), print);
		glow = 0.10 * (1.0 - print);
	}
	// Sides: clear blue ice that darkens towards the water.
	if (top < 1.0) {
		vec3 side = mix(vec3(0.27, 0.56, 0.66), vec3(0.04, 0.29, 0.40), smoothstep(0.0, 1.0, UV.y + (grain - 0.5) * 0.25));
		side *= 1.0 + 0.3 * smoothstep(0.55, 0.62, texture(noise_map, vec2(place.x + place.y, UV.y * 0.5) * 0.45).r);
		if (state.r > 1.5 && state.r < 2.5 || state.r > 3.5) {
			side *= 0.75;
		}
		color = mix(side, color, top);
	}
	// Under water the lake takes the colour away.
	float deep = smoothstep(0.05, 0.75, state.b);
	ALBEDO = mix(color, vec3(0.03, 0.29, 0.40), deep);
	EMISSION = ALBEDO * glow;
}
