// Shared response for Base15 surfaces. No extra lights or passes.
uniform float shadow_fill : hint_range(0.0,0.4) = 0.125;
uniform float edge_fill : hint_range(0.0,0.3) = 0.085;

float soft_edge(float facing) {
	float e = 1.0-clamp(facing,0.0,1.0);
	return e*e*e;
}

vec3 bounce(vec3 color, float facing, float strength) {
	return color*(shadow_fill+edge_fill*soft_edge(facing))*strength;
}
