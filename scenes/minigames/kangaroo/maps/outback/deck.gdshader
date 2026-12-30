shader_type spatial;
render_mode cull_disabled;
uniform sampler2D mineral : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool starting_line = false;
varying vec3 p;
varying float horizontal;
void vertex(){
	p = VERTEX;
	horizontal = abs(NORMAL.y);
}
void fragment(){
	vec3 color = COLOR.rgb;
	if (UV.x > .5 && UV.x < 1.5){
		// Broad, low-contrast streaks keep the planks readable in motion.
		float along = horizontal > .65 ? p.z : p.y;
		float grain = texture(mineral,vec2(p.x*.48,along*.048)).b;
		color = mix(color,vec3(.625,.442,.306),.62);
		color *= 1.0+.145*(grain-.5);
		if(starting_line && horizontal>.9 && p.y>-.01){
			color *= 1.-.21*(1.-smoothstep(.04,.38,length(vec2(abs(p.x)-4.7,p.z+5.74))));
			float line = 1.-smoothstep(.112,.122+fwidth(p.z),abs(p.z+5.38));
			color = mix(color,vec3(1.,.925,.738),line*.85);
		}

	}
	ALBEDO = color;
	METALLIC = UV.x>1.5 ? .44 : 0.;
	ROUGHNESS = UV.x>1.5 ? .46 : .81;
}
