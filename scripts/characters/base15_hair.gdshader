shader_type spatial;
render_mode cull_disabled;
#include "base15_light.gdshaderinc"
uniform vec4 root_color : source_color = vec4(0.28,0.13,0.045,1.0);
uniform vec4 tip_color : source_color = vec4(1.0,0.8,0.5,1.0);
uniform vec4 shine_color : source_color = vec4(1.0,0.92,0.82,1.0);
uniform float fiber_strength = 0.43;
uniform float gloss_strength = 0.56;
uniform float strand_roughness = 0.46;
uniform float lock_variation = 0.12;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D fiber_map : filter_linear_mipmap, repeat_enable;
varying vec3 strand;
varying float luster;
varying float highlight_limit;

void fragment() {
	// Each strip has a fixed U across its width and a tangent along the curl.
	float lock_mask = step(0.001,COLOR.a);
	vec3 detail = (texture(fiber_map,vec2(UV.x*0.44+COLOR.a,UV.y)).rgb-0.5)*lock_mask;
	NORMAL = normalize(NORMAL+fiber_strength*(TANGENT*detail.r+BINORMAL*detail.g));
	strand = normalize(TANGENT + NORMAL * 0.35 * detail.b);
	float tone = clamp((COLOR.r-0.55)*2.15 + 0.34*detail.b,0.0,1.0);
	float shade = clamp(0.08+0.92*tone+(COLOR.a-0.5)*lock_variation,0.0,1.0);
	vec3 base = mix(root_color.rgb,tint.rgb,shade);
	float ends = smoothstep(0.45,0.92,UV.y)*lock_mask;
	ALBEDO = mix(base,tip_color.rgb,0.29*ends+0.12*tone);
	// Keep bright reflections proportional to the pigment, even on dark locks.
	float pigment = dot(tint.rgb,vec3(0.2126,0.7152,0.0722));
	highlight_limit = 0.055 + 1.2*pigment;
	float crest = UV.y-0.445-0.04*COLOR.a+0.05*UV.x;
	ALBEDO += shine_color.rgb*vec3(0.25,0.33,0.48)*gloss_strength*exp(-235.0*crest*crest)*tone*lock_mask*(1.0+detail.b);
	luster = tone*(1.0+detail.b)*lock_mask;
	float band = dot(strand,VIEW)-0.07;
	float sheen = 0.32*gloss_strength*exp(-38.0*band*band)*luster*max(dot(NORMAL,VIEW),0.0);
	EMISSION = bounce(ALBEDO,dot(NORMAL,VIEW),0.64)
		+ shine_color.rgb*sheen/(1.0+2.0*sheen/highlight_limit);
	SPECULAR = 0.18;
	ROUGHNESS = strand_roughness;
}

void light() {
	float facing = smoothstep(-0.22,1.0,dot(NORMAL,LIGHT));
	vec3 h = normalize(LIGHT+VIEW);
	float axis = dot(strand,h);
	float gloss = pow(max(0.0,1.0-axis*axis),mix(72.0,14.0,strand_roughness))*pow(max(0.0,dot(NORMAL,h)),5.0);
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*facing*vec3(0.57,0.43,0.41)/PI;
	vec3 highlight = LIGHT_COLOR*ATTENUATION*gloss*luster*shine_color.rgb*gloss_strength/PI;
	float peak = max(highlight.r,max(highlight.g,highlight.b));
	SPECULAR_LIGHT += highlight/(1.0+peak/highlight_limit);
}

