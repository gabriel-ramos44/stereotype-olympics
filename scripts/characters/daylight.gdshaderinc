// Approximate diffuse ground reflection once per fragment, independent of
// camera pitch and the number of direct lights.
uniform bool indoor = false;
uniform vec3 ground_bounce = vec3(0.27, 0.125, 0.075);

vec3 reflected_ground(vec3 pigment, float world_up) {
	vec3 bounce = indoor ? vec3(0.13,0.15,0.16) : ground_bounce;
	return pigment * bounce * (1.0 - smoothstep(-0.94, 0.38, world_up));
}

// Cooler skylight in occluded areas. Thin skin retains warmer transmitted light.
vec3 daylight_shadow(float attenuation, float softness, float tissue) {
	vec3 tint = mix(vec3(0.81, 0.89, 1.0), vec3(1.0, 0.81, 0.70), tissue);
	return mix(softness * tint, vec3(1.0), attenuation);
}

// Sun-facing silhouette only. Use view-space directions in the light pass.
float daylight_edge(vec3 normal, vec3 view, vec3 light, float visibility) {
	float grazing = 1.0 - clamp(dot(normal, view), 0.0, 1.0);
	float backlight = smoothstep(-0.08, 0.33, -dot(light, view));
	return (indoor ? 0.32 : 1.0) * visibility * backlight * grazing * grazing * smoothstep(-0.18, 0.52, dot(normal, light));
}
