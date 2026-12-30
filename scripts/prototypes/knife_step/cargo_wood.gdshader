shader_type spatial;
#include "quay_contacts.gdshaderinc"
varying vec3 world;
varying float up;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform bool frame_board;
varying vec2 size;
varying vec2 face;
varying float seed;
varying vec3 along_u;
varying vec3 along_v;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	up = (MODEL_NORMAL_MATRIX*NORMAL).y;
	along_u = normalize(abs(NORMAL.x)>0.5 ? MODEL_MATRIX[2].xyz : MODEL_MATRIX[0].xyz);
	along_v = normalize(abs(NORMAL.y)>0.5 ? MODEL_MATRIX[2].xyz : MODEL_MATRIX[1].xyz);
	// BoxMesh corners include the box size, while batched trim uses instance scale.
	vec3 extent = abs(VERTEX)*2.0*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	size = abs(NORMAL.y)>0.5 ? extent.xz : vec2(abs(NORMAL.x)>0.5 ? extent.z : extent.x,extent.y);
	vec3 corner = sign(VERTEX)*0.5+0.5;
	face = abs(NORMAL.y)>0.5 ? corner.xz : vec2(abs(NORMAL.x)>0.5 ? corner.z : corner.x,corner.y);
	seed = fract(dot(MODEL_MATRIX[3].xyz,vec3(0.37,0.71,0.13)));
}

void fragment() {
	vec2 p = face*size;
	vec2 edge = min(p,size-p);
	float border = min(edge.x,edge.y);
	vec2 wood = frame_board && size.x>size.y ? p.yx : p;
	float width = size.x/max(1.0,round(size.x/0.35));
	float plank = frame_board ? seed : floor(p.x/width);
	float shade = fract(plank*0.618+seed);
	float warp = texture(grain,wood*vec2(0.29,0.11)+seed).r;
	vec2 fiber_uv = vec2(wood.x*2.8+warp*0.24,wood.y*0.074)+shade;
	float fiber = texture(grain,fiber_uv).r;
	float ridge = texture(grain,fiber_uv-vec2(0.009,0)).r-texture(grain,fiber_uv+vec2(0.009,0)).r;
	vec2 slope = (frame_board && size.x>size.y ? vec2(0,1) : vec2(1,0))*ridge*0.46;
	float metal = 0.0;
	vec3 color = mix(vec3(0.53,0.275,0.14),vec3(0.88,0.56,0.29),0.35*shade+0.65*fiber);
	if (frame_board) {
		slope += sign(face-0.5)*(1.0-smoothstep(vec2(0.0),vec2(0.019),edge))*0.85;
		color *= 1.10+0.24*(1.0-smoothstep(0.0,0.014,border));
		float radius = length(edge-0.08);
		float aa = max(fwidth(radius),0.002);
		float nail = (1.0-smoothstep(0.024-aa,0.024+aa,radius))*step(0.14,min(size.x,size.y));
		slope = mix(slope,(edge-0.08)*sign(0.5-face)*32.0,nail);
		metal = nail;
		color = mix(color,vec3(0.14,0.12,0.11)+0.66*(1.0-smoothstep(0.0,0.017,length(edge-vec2(0.075,0.072)))),nail);
	} else {
		float seam = abs(fract(p.x/width+0.5)-0.5)*width;
		float aa = max(fwidth(p.x),0.003);
		slope.x += sign(fract(p.x/width)-0.5)*(0.055+0.68*(1.0-smoothstep(0.003,0.029,seam)));
		color *= 0.55+0.45*smoothstep(0.145,0.29,border);
		color *= 0.36+0.64*smoothstep(0.006-aa,0.006+aa,seam);
	}
	float foot = smoothstep(0.0,0.53,world.y);
	float visibility = mix(0.42,1.0,foot);
	if (up > 0.5 && !frame_board) {
		visibility *= fighter_visibility(world);
	}
	float fade = 1.0-smoothstep(0.008,0.05,max(fwidth(p.x),fwidth(p.y)));
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*(along_u*slope.x+along_v*slope.y)*fade);
	ALBEDO = color*visibility;
	AO = visibility;
	EMISSION = color*vec3(0.08,0.048,0.028)*(1.0-smoothstep(0.0,1.2,world.y))*foot;
	ROUGHNESS = mix(0.65+0.17*fiber,0.32,metal);
	METALLIC = 0.62*metal;
}
