shader_type spatial;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec2 local;
varying vec2 size;
varying float top;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	local = VERTEX.xz;
	size = vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[2].xyz));
	top = max(NORMAL.y,0.0);
}

void fragment() {
	float wet = smoothstep(0.18,0.84,texture(weather,world.xz*0.54).r);
	vec2 edge = (0.5-abs(local))*size;
	vec2 rim = 1.0-smoothstep(vec2(0.0),vec2(0.008)+fwidth(local)*size,edge);
	float wear = max(rim.x,rim.y)*top;
	vec2 slope = rim*sign(local)*top;
	NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*vec3(slope.x/size.x,0.0,slope.y/size.y));
	ALBEDO = vec3(0.24,0.215,0.18)*(0.62+0.38*top+0.6*wear-0.13*wet);
	METALLIC = 0.58;
	// Cool sky on wet edges and warm spill from the drain lights.
	float grazing = 1.0-clamp(dot(NORMAL,VIEW),0.0,1.0);
	float sheen = (0.32+0.68*wet)*(0.35*top+wear+grazing*grazing);
	float lamp = exp(-0.85*abs(13.0-abs(world.z))-0.8*abs(world.x));
	EMISSION = vec3(0.105,0.105,0.11)*sheen+vec3(0.32,0.19,0.07)*lamp*(wear+0.3*top);
	ROUGHNESS = mix(0.41,0.18,wet);
	SPECULAR = 0.65;
}
