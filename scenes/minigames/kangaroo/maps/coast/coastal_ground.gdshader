shader_type spatial;
uniform sampler2D coastal_noise : repeat_enable, filter_linear_mipmap;
varying vec3 p;
varying vec3 n;
void vertex(){
	p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	n=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
float shore(float z){
	return -23.0+6.0*sin(z*.038)+2.5*sin(z*.11)+60.0*exp(-pow(abs(z+165.0)/45.0,2.0));
}
float noise(vec2 q){
	return texture(coastal_noise,q/32.0).r;
}
void fragment(){
	float inland=shore(p.z)-p.x;
	float grain=sin(p.x*23.0+p.z*11.0)*sin(p.z*31.0-p.x*17.0);
	float seam=noise(vec2(p.y*.65,p.z*.07)+vec2(noise(p.xz*.12)*1.5,0));
	float band=smoothstep(.56,.78,seam)*noise(p.xz*.31);
	float patch=noise(p.xz*.17)*2.0-1.0;
	vec3 dry_sand=vec3(.67,.54,.415);
	vec3 wet_sand=vec3(.46,.36,.27);
	float tide=inland+sin(p.z*.57)*.26+patch*.58;
	float wet=1.0-smoothstep(3.2,4.55,tide);
	float dune=smoothstep(5.,12.,inland);
	float ripple=sin(11.*tide+noise(p.xz*.54)*4.);
	float sand_detail=1.-smoothstep(28.,68.,length(VERTEX));
	vec3 beach=mix(dry_sand,wet_sand,wet)*(1.0+patch*.052+grain*.018*sand_detail);
	beach*=1.+dune*(ripple*.045*sand_detail+.075*(noise(p.xz*.49)-.5));
	beach+=vec3(.045,.035,.017)*exp(-abs(tide-4.65)*1.9);
	vec3 limestone=mix(vec3(.36,.21,.12),vec3(.62,.41,.24),noise(vec2(p.y*.24,p.z*.05)));
	float ledge=p.y+.58*patch+.25*sin(p.z*.72);
	float fracture=noise(vec2(p.z*1.6+p.y*.12,p.y*.26));
	float strata=smoothstep(.67,.94,sin(ledge*2.35+.47*fracture));
	limestone*=1.03-band*.25+grain*.012+patch*.16-.085*strata*(.45+fracture)-.12*smoothstep(.68,.94,fracture);
	float slope=1.0-clamp(normalize(n).y,0.0,1.0);
	float height=p.y-min(-9.6+inland*.095,-6.5);
	float exposed=max(smoothstep(.08,.40,slope),smoothstep(.35,1.75,height));
	float vegetation=(1.0-smoothstep(.12,.42,slope))*smoothstep(5.0,11.0,height);
	float coverage=smoothstep(.16,.72,noise(p.xz*.045)+patch*.22);
	vec3 scrub=mix(vec3(.095,.165,.101),vec3(.30,.37,.155),.5+.5*patch);
	vec3 cliff=mix(limestone,scrub,vegetation*(.38+.62*coverage));
	float upland=smoothstep(20.0,34.0,inland-32.0)*smoothstep(9.0,16.0,height);
	float heath=upland*(1.0-smoothstep(.32,.64,slope))*smoothstep(.10,.48,noise(p.xz*.034)+patch*.17);
	cliff=mix(cliff,mix(vec3(.045,.075,.047),vec3(.135,.155,.082),.5+.5*patch),heath);
	ALBEDO=mix(beach,cliff,exposed);
	ROUGHNESS=mix(.94,.37,wet*(1.-exposed));
}
