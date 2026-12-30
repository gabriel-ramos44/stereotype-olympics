shader_type spatial;
uniform sampler2D mineral : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 world;
varying vec3 axis;
varying float depth;

void vertex(){
	world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	axis = abs(MODEL_NORMAL_MATRIX*NORMAL);
	depth = UV.x;
}
float cracks(vec2 p){
	vec2 cell=floor(p);
	vec2 dist=vec2(9.);
	for(int i=-1;i<=1;i++){
		for(int j=-1;j<=1;j++){
			vec2 k=vec2(float(i),float(j));
			vec3 q=fract((cell+k).xyx*vec3(.1031,.1030,.0973));
			q+=dot(q,q.yzx+33.33);
			vec2 delta=k+.12+.76*fract((q.xx+q.yz)*q.zy)-fract(p);
			float r=dot(delta,delta);
			dist=vec2(min(r,dist.x),min(max(dist.x,r),dist.y));
		}
	}
	return dist.y-dist.x;
}
void fragment(){
	bool top = axis.y>.72;
	vec2 plane = top ? world.xz : vec2(world.x+world.z,world.y);
	vec4 broad = texture(mineral,plane*.159);
	vec4 grit = texture(mineral,plane*.74);
	float fleck = grit.a-.5;
	float stain = broad.b-.5;
	float t = depth+.095*stain+.026*(grit.b-.5);
	float band = t*2.65 + .092*sin(world.x*2.+world.z*1.74);
	float joint = abs(fract(band)-.5);
	float seam = 1.-smoothstep(.014,.076+fwidth(band),joint);
	float color_shift = .5+.5*sin(floor(band+.5)*7.92);
	vec3 rock = mix(vec3(.462,.202,.125),vec3(.633,.303,.162),color_shift);
	rock *= 1.-.26*seam+.08*sin(band*26.)-.22*smoothstep(.3,3.,depth);
	vec3 gold = mix(vec3(.74,.41,.225),vec3(.86,.638,.36),1.-smoothstep(0.,.17,t));
	float cap = 1.-smoothstep(.14,.19,t);
	vec3 base = mix(rock,gold,cap);
	float fissure = 1.-smoothstep(.002,.016+fwidth(broad.b),abs(broad.b-.47));
	base *= 1.+stain*.21+(grit.b-.5)*.16+fleck*.17-.22*fissure*smoothstep(.48,.71,grit.b);
		if(top){
		float gap=cracks(plane*1.17+vec2(stain,grit.b)*.072);
		float aa=max(.004,fwidth(gap));
		float line=1.-smoothstep(.004,.014+aa,gap);
		float lip=1.-smoothstep(.023,.044+aa,gap);
		base*=1.+(.095*lip-.34*line)*smoothstep(.31,.63,broad.b)*(1.-smoothstep(.05,.23,aa));
	}
	ALBEDO = base;
	ROUGHNESS = .89;
	SPECULAR = .19;
	vec2 slope = (grit.rg-.5)*.55+(broad.rg-.5)*.26;
	vec3 relief = top ? vec3(slope.x,0.,slope.y) : vec3(slope.x,slope.y+.26*seam*sign(fract(band)-.5),slope.x);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*relief);
}
