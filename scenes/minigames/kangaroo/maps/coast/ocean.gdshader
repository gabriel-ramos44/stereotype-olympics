// Coastal adaptation of techniques evaluated in Taillight Games' Pixel Water Shader.
// Procedural noise replaces texture dependencies. TIME drives presentation only.
shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D scene_color : hint_screen_texture, filter_linear;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest;
uniform bool refraction_enabled = true;
uniform float refraction_strength = .008;
uniform sampler2D water_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D waterline : repeat_disable, filter_linear_mipmap;
uniform vec3 sun_direction = vec3(.660,.358,-.660);
varying vec3 world_point;

float noise(vec2 p) {
 return texture(water_noise,p/32.0).r;
}
// Two crossing wave trains travel inland. Use their slopes for highlights
// even where the distant water mesh is too coarse to resolve each crest.
const vec2 PRIMARY = vec2(.325,.078);
const vec2 SECONDARY = vec2(.49,-.265);
vec2 phases(vec2 p) {
 return vec2(dot(p,PRIMARY)+TIME*1.23+.46*sin(p.y*.12+TIME*.34),
             dot(p,SECONDARY)+TIME*1.69+.38*sin(p.x*.17-TIME*.38));
}
float swell(vec2 p) {
 vec2 waves=sin(phases(p));
 return dot(waves,vec2(.225,.105))+.045*waves.x*waves.x;
}
float shore(float z) {
 return -23.0+6.0*sin(z*.038)+2.5*sin(z*.11)+60.0*exp(-pow(abs(z+165.0)/45.0,2.0));
}
void vertex() {
 vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 VERTEX.y+=swell(p.xz)*(1.-smoothstep(150.,320.,length(p.xz)));
 world_point=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
 vec2 p=world_point.xz;
 float coast_distance=max(p.x-shore(p.y),0.0);
 float shoal=exp(-coast_distance*.025);
 vec2 drift1=vec2(TIME*.37,TIME*.095);
 vec2 drift2=vec2(TIME*.14,-TIME*.25);
 float epsilon=.12;
 float dx=noise((p+vec2(epsilon,0))*.6+drift1)-noise((p-vec2(epsilon,0))*.6+drift1);
 dx+=noise((p+vec2(epsilon,0))*.93+drift2)-noise((p-vec2(epsilon,0))*.93+drift2);
 float dz=noise((p+vec2(0,epsilon))*.6+drift1)-noise((p-vec2(0,epsilon))*.6+drift1);
 dz+=noise((p+vec2(0,epsilon))*.93+drift2)-noise((p-vec2(0,epsilon))*.93+drift2);
 // Short wind ripples across the broad swell, softened toward the horizon.
 vec2 wind=vec2(dot(p,vec2(.64,.77)),dot(p,vec2(-.77,.64)));
 float chop=noise(wind*vec2(.78,3.8)+vec2(.19,-.91)*TIME)-.5;
 float ripple=chop*(1.-smoothstep(40.,140.,length(VERTEX)));
 vec2 phase=phases(p);
 vec2 heights=sin(phase);
 vec2 slope=cos(phase);
 vec2 tilt=PRIMARY*slope.x*(.225+.09*heights.x)+SECONDARY*slope.y*.105;
 dx+=.19*ripple+tilt.x;
 dz+=tilt.y;
 dz-=.23*ripple;
 NORMAL=normalize(mat3(VIEW_MATRIX)*normalize(vec3(-dx*.82,1.0,-dz*.82)));
 float breakup=noise(p*.7+drift2);
 float wave=coast_distance*.93+noise(p*.21)*1.7+TIME*2.2;
 float wash=sin(wave+breakup*.72);
 float foam=smoothstep(.68,.98,wash)*exp(-coast_distance*.145)*smoothstep(.32,.64,breakup*.55+noise(p*2.4+drift2)*.45);
 float peak=dot(heights,vec2(.67,.33));
 float whitecap=smoothstep(.68,.96,peak+breakup*.18)*smoothstep(.32,.76,breakup)*.43;
 whitecap*=1.-smoothstep(60.,170.,length(VERTEX));
 vec3 water=mix(vec3(.018,.29,.55),vec3(.015,.79,.74),shoal);
 water*=.9+.2*noise(p*.11+drift2);
 // Reconstruct the opaque scene in the current viewport, including orthographic views.
 float raw_depth=texture(scene_depth,SCREEN_UV).r;
 #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 vec3 ndc=vec3(SCREEN_UV,raw_depth)*2.0-1.0;
 #else
 vec3 ndc=vec3(SCREEN_UV*2.0-1.0,raw_depth);
 #endif
 vec4 behind=INV_PROJECTION_MATRIX*vec4(ndc,1.0);
 behind.xyz/=behind.w;
 float thickness=max(-behind.z+VERTEX.z,0.0);
 vec3 bottom=(INV_VIEW_MATRIX*vec4(behind.xyz,1.0)).xyz;
 float vertical_depth=max(world_point.y-bottom.y,0.0);
 float flecks=noise(p*3.7+drift1*1.9);
 float contact=1.0-smoothstep(.009,.046+breakup*.093,vertical_depth);
 contact*=.45+.55*smoothstep(.22,.65,flecks);
 contact=max(contact,(1.0-smoothstep(.09,.83,thickness))*smoothstep(.24,.62,breakup*.6+flecks*.4));
 foam=max(foam,contact);
 vec2 refracted_uv=clamp(SCREEN_UV+vec2(dx,dz)*refraction_strength*smoothstep(0.0,1.5,thickness),vec2(.002),vec2(.998));
 // Reject distortion that samples an object above the surface.
 float shifted_depth=texture(scene_depth,refracted_uv).r;
 #if CURRENT_RENDERER == RENDERER_COMPATIBILITY
 vec3 shifted_ndc=vec3(refracted_uv,shifted_depth)*2.0-1.0;
 #else
 vec3 shifted_ndc=vec3(refracted_uv*2.0-1.0,shifted_depth);
 #endif
 vec4 shifted=INV_PROJECTION_MATRIX*vec4(shifted_ndc,1.0);
 shifted.xyz/=shifted.w;
 if(-shifted.z < -VERTEX.z) { refracted_uv=SCREEN_UV; }
 vec3 under=texture(scene_color,refracted_uv).rgb;
 // Keep marine animals visible through a short water column.
 float transmission=exp(-thickness*.26);
 vec2 bed=bottom.xz+vec2(dx,dz)*.46;
 vec2 flow=vec2(noise(bed*.6+drift1),noise(bed*.72+drift2))-.5;
 vec2 q=bed*.99+flow*.57;
 float lines=abs(noise(q+drift1)-noise(q*1.13+drift2));
 float caustic=(1.-smoothstep(.013,.092,lines))*exp(-vertical_depth*.31);
 caustic*=smoothstep(.04,.8,vertical_depth)*(1.-smoothstep(20.,55.,length(VERTEX)));
 vec3 surface=water;
 if(refraction_enabled) {
  vec3 tinted=under*vec3(.53,.96,.88)+vec3(.015,.14,.17);
  surface=mix(water,tinted,transmission*.87);
 }
 surface+=vec3(.32,.33,.22)*caustic;
 surface+=vec3(.025,.10,.085)*(peak*.6-tilt.x*2.4)*(1.-smoothstep(70.,180.,length(VERTEX)));
 float fresnel=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),4.0);
 vec3 reflected=normalize((INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz);
 float alignment=max(dot(reflected,sun_direction),0.);
 vec3 sky=mix(vec3(.24,.59,.93),vec3(1.,.82,.64),pow(alignment,8.));
 surface=mix(surface,sky,fresnel*.59);
 float crest=smoothstep(.16,.42,ripple+dz*.55);
 surface+=vec3(.095,.149,.16)*crest*(.35+fresnel);
 // Keep the distant solar path soft and break it into small highlights nearby.
 float facets=noise(wind*vec2(2.3,7.8)+vec2(.27,-1.3)*TIME);
 float sparkle=smoothstep(.49,.81,facets+.22*ripple);
 float glitter=pow(alignment,490.)*(.27+.76*sparkle)+pow(alignment,58.)*.105;
 glitter+=pow(alignment,16.)*sparkle*smoothstep(.14,.37,ripple+dx*.4)*.52;
 // Baked proximity to the actual cross sections of the piles and rocks.
 float proximity=texture(waterline,(p+vec2(200.,250.)+vec2(dx,dz)*.48)/400.).r;
 float shelter=smoothstep(.04,.78,proximity);
 surface*=1.-.29*shelter;
 glitter*=1.-.86*shelter;
 float fringe=smoothstep(.12,.47,proximity)*(1.-smoothstep(.53,.84,proximity));
 foam=max(foam,fringe*smoothstep(.32,.72,breakup*.56+flecks*.44)*.52);
 float froth=clamp(foam+whitecap,0.,1.);
 vec3 sea=mix(surface,vec3(.88,.96,.98),froth);
 // Diffuse scattering survives the long shadows of the sea stacks.
 EMISSION=sea*.59+vec3(1.,.82,.54)*glitter*(1.-froth);
 ALBEDO=sea*.41;
 ROUGHNESS=.42+froth*.41;
 SPECULAR=.105;
}
