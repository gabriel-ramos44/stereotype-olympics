shader_type spatial;
uniform vec3 paint : source_color;
uniform float half_width;
uniform float slope;
uniform float half_height;
varying vec3 p;
void vertex(){ p=VERTEX; }
void fragment(){
 float occlusion=1.;
 float h=half_width>0.?half_height-p.y:-p.y-p.z*slope;
 float plank=p.x/.37;
 float seam=1.-smoothstep(.006,.023+fwidth(plank),abs(fract(plank)-.5));
 float board=floor(plank+.5);
 float across=fract(plank+.5)-.5;
 float wave=sin(2.1*p.z+board*1.8)+.35*sin(4.3*p.z-board);
 float grain=sin(65.*p.x+wave*1.6)+.38*sin(146.*p.x+wave*3.);
 float near_detail=1.-smoothstep(.025,.16,fwidth(plank));
 float joint=abs(fract(p.z/3.2+fract(board*.381+.25))-.5)*3.2;
 float split=(1.-smoothstep(.002,.014+fwidth(p.z),joint))*near_detail;
 float lip=smoothstep(.41,.48,abs(across))*sign(across)*near_detail;
 if(h<.003 && (half_height==0. || half_width>0.)){
  NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*vec3(.24*lip+.014*grain*near_detail,0.,0.));
 }
 vec3 timber=vec3(.655,.47,.296)*(1.+.063*sin(board*37.)+.02*grain*near_detail-.26*seam-.22*split);
 vec3 cream=vec3(1.,.91,.735);
 vec3 edge=mix(paint,cream,1.-smoothstep(.069,.09,h));
 edge*=1.-.27*smoothstep(.37,.48,h);
 edge*=1.-.13*smoothstep(.29,.42,h)*(1.-smoothstep(.42,.45,h));
 edge*=1.+.024*sin(72.*h+wave)*near_detail;
 if(half_width>0.){
  float margin=half_width-max(abs(p.x),abs(p.z));
  timber=mix(timber,cream,1.-smoothstep(.115,.135,margin));
  if(half_width>5.){
   if(abs(p.z+5.55)<.075) timber=cream;
   vec2 side=vec2(abs(p.x),p.z);
   float post=min(length(side-vec2(4.55,-5.8)),length(side-vec2(5.82,-2.4)));
   post=min(post,min(length(side-vec2(5.82,1.6)),length(side-vec2(5.82,5.7))));
   occlusion*=mix(.48,1.,smoothstep(.18,.68,post));
   float z=p.z+4.75-.49*abs(p.x);
   float arrows=min(abs(z),abs(z-.48));
   if(abs(p.x)<.96 && arrows<.105) timber=cream;
  }
 }
 ALBEDO=mix(timber,edge,smoothstep(.003,.025,h));
 if(half_width==0. && half_height>0.){
  float y=p.y+half_height;
  float slat=fract(y*2.5);
  vec3 wall=vec3(.43,.255,.135)*(.91+.08*sin(floor(y*2.5)*17.)+.09*smoothstep(.0,.08,slat));
  float band=abs(abs(p.y)-half_height+.49);
  ALBEDO=band<.4?(band<.295?paint:cream):wall;
 }
 vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
 float rim=1.-smoothstep(.085,.17,h);
 occlusion*=1.-.24*rim*(1.-abs(n.y));
 occlusion*=1.-.13*seam*max(n.y,0.);
 ALBEDO*=occlusion;
 EMISSION=vec3(.02,.10,.115)*max(-n.y,0.)*occlusion;
 ROUGHNESS=.81;
}
