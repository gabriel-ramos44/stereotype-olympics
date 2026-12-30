shader_type spatial;
varying vec3 local;
varying vec3 world;
void vertex(){
 local=VERTEX;
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
 vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
 float depth=-local.y;
 float above_sea=world.y+9.6;
 float joint=smoothstep(.34,1.9,depth);
 float bindings=1.-smoothstep(.14,.34,abs(depth-1.04));
 float rope=smoothstep(.51,.64,COLOR.g);
 float ao=mix((.68+.32*joint)*(1.-bindings*.23),.86,rope);
 float wet=1.-smoothstep(.42,1.36,above_sea+.12*sin(world.x*8.+world.z*4.));
 float weave=sin((local.x+local.z)*76.+local.y*48.);
 float grain=rope*weave*.11+sin(local.x*52.+local.z*71.+sin(local.y*.85))*.034;
 float bounce=1.-smoothstep(.0,8.,above_sea);
 ALBEDO=COLOR.rgb*(1.+grain)*ao*(1.-wet*.28);
 EMISSION=vec3(.012,.103,.125)*bounce*ao*(1.-max(n.y,0.))+COLOR.rgb*.083*(1.-joint);
 ROUGHNESS=mix(.87,.42,wet);
}
