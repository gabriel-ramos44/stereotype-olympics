shader_type spatial;
#define STADIUM_PORTRAIT
#include "appearance_layers.gdshaderinc"
#include "base15_light.gdshaderinc"
uniform float scatter = 0.19;
varying float skin_sheen;
uniform bool stadium_light = false;
varying float ground_fill;

uniform bool modular_face = false;
uniform int blink_index = 1;
uniform bool blinking = false;
uniform sampler2D brow_atlas : source_color, filter_linear, repeat_disable;
uniform vec4 brow_color : source_color;
uniform vec4 eye_color : source_color;
uniform float nose_width = 0.062;
uniform float relief = 0.0;
uniform vec2 eye_scale = vec2(1.0);
uniform vec2 mouth_scale = vec2(1.0);
uniform vec2 gaze;
uniform vec2 brow_adjustment;
uniform bool breathing = false;
uniform bool use_markings = false;
uniform sampler2D markings : source_color, filter_linear, repeat_disable;
uniform float face_blend = 1.0;
uniform int previous_expression;
uniform int previous_mouth;
varying float eye_gloss;

vec4 cell(sampler2D atlas, vec2 coord, int index, float cols) {
	vec2 p = clamp(coord,vec2(0.012),vec2(0.988));
	return texture(atlas,vec2((p.x+float(index))/cols,p.y));
}

vec4 layer(sampler2D atlas, vec2 coord, int before, int current, float cols) {
	vec4 result = cell(atlas,coord,current,cols);
	if (face_blend < 1.0 && before != current) {
		vec4 old = cell(atlas,coord,before,cols);
		float alpha = mix(old.a,result.a,face_blend);
		result = vec4(mix(old.rgb*old.a,result.rgb*result.a,face_blend)/max(alpha,0.0001),alpha);
	}
	return result;
}

// Limbs taken from a donor mesh carry a zero red vertex channel.
uniform sampler2D limb_texture : source_color, filter_linear, repeat_disable;
uniform vec3 skin_gain = vec3(1.0);
uniform float rider_exposure = 1.0;

void fragment() {
	eye_gloss = 0.0;
	skin_sheen = 0.22+0.23*smoothstep(2.4,3.15,UV2.y);
	float height = 0.0;
	vec3 pigment = (COLOR.r < 0.5 ? texture(limb_texture, UV).rgb : texture(skin_texture, UV).rgb)*skin_gain;
	vec2 face = (UV2 - face_rect.xy) / face_rect.zw;
	if (COLOR.a > 0.99 && all(greaterThan(face,vec2(0.0))) && all(lessThan(face,vec2(1.0)))) {
		vec2 nose = vec2(max(abs(face.x-0.5)-nose_width,0.0), (face.y-0.586)*0.73);
		float width = max(fwidth(nose.y),0.002);
		float mark = 1.0-smoothstep(0.032-width,0.032+width,length(nose));
		pigment = mix(pigment,pigment*vec3(0.62,0.43,0.36),mark);
		vec2 lips = vec2(0.5,0.84);
		vec2 scale = mouth_scale;
		if (breathing) { scale.y *= 1.0+0.12*sin(TIME*5.0); }
		vec4 mouth = layer(mouth_atlas,lips+(face-lips)/max(scale,vec2(0.01)),previous_mouth,mouth_frame,mouth_columns);
		if (modular_face) {
			vec2 center = vec2(face.x<0.5 ? 0.25 : 0.75,0.365);
			vec2 uv = center+(face-center)/max(eye_scale,vec2(0.01));
			float eyes = blinking ? cell(expression_atlas,uv,blink_index,atlas_columns).a :
				layer(expression_atlas,uv-gaze*vec2(0.033,0.021),previous_expression,expression_frame,atlas_columns).a;
			vec2 brow_uv = face;
			brow_uv.y += 0.04*brow_adjustment.x+0.23*(abs(face.x-0.5)-0.25)*brow_adjustment.y;
			if (use_markings) {
				vec4 marks = texture(markings,face);
				pigment = mix(pigment,marks.rgb,marks.a);
			}
			float brow = layer(brow_atlas,brow_uv,previous_expression,expression_frame,atlas_columns).a;
			pigment = mix(pigment,brow_color.rgb,brow);
			pigment = mix(pigment,eye_color.rgb,eyes);
			eye_gloss = eyes;
			skin_sheen = 0.24+0.49*mark;
			float dome = exp(-dot(nose,nose)*790.0);
			height = relief*(0.054*dome+0.007*brow-0.005*eyes-0.007*mouth.a);
			pigment *= 1.0-0.09*dome*(1.0-mark);
		} else {
			vec4 eyes = cell(expression_atlas,face,expression_frame,atlas_columns);
			pigment = mix(pigment,eyes.rgb,eyes.a);
		}
		pigment = mix(pigment,mouth.rgb,mouth.a);
	}
	// Derive a surface gradient in view space, independent of UV seams.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 x = cross(dy,NORMAL);
	vec3 y = cross(NORMAL,dx);
	float det = dot(dx,x);
	NORMAL = normalize(NORMAL-sign(det)*(dFdx(height)*x+dFdy(height)*y)/max(abs(det),0.0000001));
	// UV2.y is the bind-pose height measured down from the brow.
	ground_fill = stadium_light ? smoothstep(4.55,5.0,UV2.y) : 0.0;
	pigment *= rider_exposure;
	ALBEDO = pigment;
	ROUGHNESS = 0.79-0.18*skin_sheen-0.31*eye_gloss;
	SPECULAR = 0.24;
	float sky = clamp(dot(NORMAL,vec3(-0.35,0.52,0.78)),0.0,1.0);
	EMISSION = pigment*shadow_fill*sky*0.52 + bounce(pigment,dot(NORMAL,VIEW),stadium_light ? 1.94 : 1.34);
}

void light() {
	// Compress highlights from the stadium's rear sun on rounded fingers and toes.
	float nl = dot(NORMAL,LIGHT);
	float direct = max(nl,0.0);
	float wrap = max((nl+scatter)/(1.0+scatter)-direct,0.0);
	float back = stadium_light ? smoothstep(0.0,0.45,-LIGHT.z) : 0.0;
	vec3 soft = vec3(direct)+vec3(1.0,0.53,0.34)*wrap*(1.0-eye_gloss);
	float rim = soft_edge(dot(NORMAL,VIEW))*max(-nl,0.0);
	soft += vec3(1.0,0.34,0.18)*rim*scatter;
	DIFFUSE_LIGHT += LIGHT_COLOR*ATTENUATION*soft*(1.0-0.64*back)*(1.0-0.48*ground_fill)/PI;
	float shine = pow(max(dot(NORMAL,normalize(LIGHT+VIEW)),0.0),15.0+20.0*skin_sheen+18.0*eye_gloss);
	SPECULAR_LIGHT += LIGHT_COLOR*ATTENUATION*shine*(0.012+0.033*skin_sheen+0.14*eye_gloss)*(1.0-back)/PI;
}

