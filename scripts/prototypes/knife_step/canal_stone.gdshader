shader_type spatial;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec2 face;
varying vec2 size;
varying float seed;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	face = abs(NORMAL.y)>0.5 ? VERTEX.xz : (abs(NORMAL.x)>0.5 ? VERTEX.zy : VERTEX.xy);
	size = abs(NORMAL.y)>0.5 ? scale.xz : (abs(NORMAL.x)>0.5 ? scale.zy : scale.xy);
	seed = fract(dot(MODEL_MATRIX[3].xyz,vec3(1.71,2.37,0.79)));
}

void fragment() {
	vec2 p = vec2(world.x+world.y*0.36,world.z+world.y);
	float stain = texture(weather,p*0.34).r;
	float grit = texture(weather,p*2.8+seed).r;
	vec2 edge = (0.5-abs(face))*size;
	float joint = smoothstep(0.0,0.017,min(edge.x,edge.y)+0.012*(grit-0.5));
	float damp = 1.0-smoothstep(0.05,0.72,world.y+0.6*(stain-0.5));
	vec3 rock = mix(vec3(0.31,0.29,0.26),vec3(0.46,0.412,0.35),seed);
	float dirt = smoothstep(0.23,0.64,stain+0.26*(grit-0.5));
	ALBEDO = rock*(0.65+0.35*joint)*(0.68+0.31*dirt+0.24*grit)*(1.0-0.21*damp);
	AO = 0.55+0.45*joint;
	ROUGHNESS = 0.83-damp*(0.23+0.33*dirt);
}
