shader_type spatial;
render_mode cull_disabled;
uniform sampler2D leaf_mask : source_color;
void vertex(){
 vec3 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 float breeze=sin(pos.z*.51+TIME*1.45)+.34*sin(pos.x*2.3+TIME*2.8);
 VERTEX.z+=breeze*.009*smoothstep(.13,.72,VERTEX.y);
}
void fragment(){
 vec4 leaf=texture(leaf_mask,UV);
 float lightness=smoothstep(.11,.87,leaf.r);
 ALBEDO=mix(vec3(.09,.225,.17),vec3(.43,.54,.245),lightness);
 EMISSION=ALBEDO*.14;
 ROUGHNESS=.94;
 ALPHA=leaf.a;
 ALPHA_SCISSOR_THRESHOLD=.42;
}
