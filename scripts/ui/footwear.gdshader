shader_type spatial;
#include "res://scripts/characters/daylight.gdshaderinc"

// Baked per part. UV selects skin and polished leather, alpha stores roughness.
void vertex() {
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	}
}

void fragment() {
	float up = dot(NORMAL, VIEW_MATRIX[1].xyz);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float softbox = max(dot(NORMAL, normalize(vec3(-0.35,0.75,0.56))),0.0);
	float white = smoothstep(0.65, 0.95, min(COLOR.r,min(COLOR.g,COLOR.b)));
	ALBEDO = COLOR.rgb * (0.9 + 0.09*up - 0.23*white - 0.16*UV.x);
	ROUGHNESS = COLOR.a;
	SPECULAR = 0.17 - UV.y*0.035;
	EMISSION = COLOR.rgb*(0.035 + UV.x*0.13);
	EMISSION += 0.35 * reflected_ground(COLOR.rgb, up);
	EMISSION += UV.x*vec3(1.0,0.68,0.43)*(0.10*softbox+0.08*edge);
	EMISSION += UV.y*(indoor ? vec3(0.84,0.93,1.0) : vec3(1.0,0.87,0.76))*(0.17*pow(softbox,12.0)+0.045*edge);
	AO = 1.0 - UV2.x;
	EMISSION *= 1.0 - UV2.x;
}
