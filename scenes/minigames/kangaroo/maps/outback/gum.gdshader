shader_type spatial;
render_mode cull_disabled;
uniform sampler2D mineral : repeat_enable, filter_linear_mipmap;
varying vec3 world;
void vertex(){
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec4 detail=texture(mineral,vec2(world.x+world.z,world.y)*vec2(.74,.31));
	vec3 tint=COLOR.rgb;
	if(UV.x>3.5){
		NORMAL=normalize(NORMAL*.48+mat3(VIEW_MATRIX)*vec3(0.,.84,0.));
		tint*=.91+.28*detail.b;
		EMISSION=tint*vec3(.115,.105,.047);
	}else{
		tint*=.69+.34*detail.b+.07*detail.a;
	}
	ALBEDO=tint;
	ROUGHNESS=.98;
	SPECULAR=.12;
}
