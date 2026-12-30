shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tone : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float section_length;
uniform bool paving = true;
uniform bool sidewalk = false;
uniform bool curb = false;
varying vec2 ground;
varying vec2 curb_profile;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
	curb_profile = VERTEX.zy;
}

float tile_noise(vec2 cell) {
	vec3 seed = fract(cell.xyx * vec3(0.1031,0.1030,0.0973));
	seed += dot(seed,seed.yzx+33.33);
	return fract((seed.x+seed.y)*seed.z);
}

void fragment() {
	vec3 color = tone.rgb;
	vec2 footprint = fwidth(ground);
	// Distances to the road boundaries and the narrow refuge in each section.
	float across = abs(mod(ground.y+2.0+0.5*section_length,section_length)-0.5*section_length);
	float gutter = abs(across-10.0);
	if (curb) {
		float seam = abs(fract(ground.x/1.25)-0.5)*1.25;
		float bevel = smoothstep(0.057,0.095,abs(curb_profile.x));
		color *= 1.0-0.18*bevel+0.10*smoothstep(0.025,0.055,curb_profile.y);
		color *= 0.72+0.28*smoothstep(0.004,0.016+footprint.x,seam);
	} else if (paving) {
		vec2 size = sidewalk ? vec2(0.94,0.70) : vec2(0.55);
		vec2 slab = ground/size;
		if (sidewalk) {
			slab.x += mod(floor(slab.y),2.0)*0.5;
		}
		float variation = tile_noise(floor(slab))-0.5;
		vec2 edge = (0.5-abs(fract(slab)-0.5))*size;
		float dist = min(edge.x,edge.y);
		float aa = max(footprint.x,footprint.y);
		float joint = 1.0-smoothstep(0.003,0.011+aa,dist);
		float lip = 1.0-smoothstep(0.012,0.028+aa,dist);
		color *= 1.0+variation*vec3(0.067,0.091,0.104);
		color *= 1.0-0.17*joint+0.045*lip;
		color *= 0.98+textureLod(albedo_map,ground*0.18,4.0).r*0.05;
	} else {
		float grain = texture(albedo_map,ground*0.11).r;
		float wash = textureLod(albedo_map,ground*0.047,5.0).r;
		color *= clamp(0.91+grain*0.38+wash*0.15,0.91,1.10);
		float edge = min(gutter-0.095,across-1.0);
		color *= 0.72+0.18*smoothstep(0.0,0.14,edge)+0.10*smoothstep(0.0,0.58,edge);
	}
	ALBEDO = color;
	ROUGHNESS = paving ? 0.84 : 0.93;
	SPECULAR = 0.13;
}
