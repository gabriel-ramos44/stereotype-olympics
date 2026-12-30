shader_type spatial;
uniform sampler2D mineral : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec4 dust = texture(mineral,world.xz*.082);
	vec4 patches = texture(mineral,world.xz*.013);
	float sand = smoothstep(.37,.76,patches.b+.22*(dust.b-.5));
	vec3 tint = mix(vec3(.597,.311,.208),vec3(.765,.421,.25),sand);
	ALBEDO = mix(COLOR.rgb,tint,.40)*(.925+.095*(dust.b-.5)+.13*(patches.a-.5)+.09*(dust.a-.5));
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(dust.r-.5,0.,dust.g-.5)*.34);
	ROUGHNESS = .96;
	SPECULAR = .12;
}
