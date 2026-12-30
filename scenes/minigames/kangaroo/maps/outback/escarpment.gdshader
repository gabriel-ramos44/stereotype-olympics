shader_type spatial;
render_mode cull_disabled;
uniform sampler2D mineral : repeat_enable, filter_linear_mipmap;
varying vec3 world;
void vertex(){
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	vec2 plane=vec2(world.x+world.z,world.y);
	float streak=texture(mineral,plane*vec2(.044,.006)).b;
	float layer=texture(mineral,plane*vec2(.004,.052)).b;
	float weather=texture(mineral,plane*.009).b;
	float haze=smoothstep(75.,315.,distance(CAMERA_POSITION_WORLD,world));
	vec3 stone=COLOR.rgb*(.48+.27*streak+.22*layer+.22*weather);
	ALBEDO=stone*(1.-.74*haze);
	EMISSION=vec3(.38,.35,.48)*haze;
	ROUGHNESS=1.;
	SPECULAR=0.;
}
