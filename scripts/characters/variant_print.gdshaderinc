uniform vec4 variant_fabric : source_color = vec4(0.0);
uniform vec4 variant_flower : source_color = vec4(0.0);
uniform vec4 variant_shorts : source_color = vec4(0.0);

// Separate teal cloth and pink petals from leaves, edging and gold buttons.
vec3 printed_fabric(vec3 paint) {
	float teal = smoothstep(0.025,0.15,min(paint.b,paint.g)-paint.r);
	float pink = smoothstep(0.02,0.14,paint.r-paint.g)*smoothstep(-0.12,0.02,paint.b-paint.g);
	vec3 result = mix(paint,variant_fabric.rgb*max(paint.b,paint.g)/0.645,teal*variant_fabric.a);
	return mix(result,variant_flower.rgb*paint.r,pink*variant_flower.a);
}
