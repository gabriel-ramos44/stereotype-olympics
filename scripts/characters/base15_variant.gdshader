shader_type spatial;
render_mode cull_disabled;
#include "variant_print.gdshaderinc"
#include "base15_light.gdshaderinc"
uniform sampler2D cloth_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D finish_map : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec4 cloth_tint : source_color = vec4(1.0);
uniform bool print_enabled;
uniform bool solid;
uniform int textile : hint_enum("Cotton","Linen","Suit","Denim") = 0;
uniform float weave_strength = 0.026;
// Separate dye for a dark vest painted on the same map as a light tunic.
uniform bool vest_enabled;
uniform vec4 vest_tint : source_color = vec4(1.0);
// Follows skin_gain on the skin painted inside shoes and collars.
uniform vec3 bare_gain = vec3(1.0);

void fragment() {
	vec3 paint = texture(cloth_map,UV).rgb;
	// R leather, G metal, B rubber or protected trim (half intensity).
	vec3 mask = texture(finish_map,UV).rgb;
	float rubber = smoothstep(0.6,0.95,mask.b);
	float fabric = 1.0-clamp(mask.r+mask.g+mask.b*2.0,0.0,1.0);
	// Half blue is skin. The blend from leather to a rubber sole also crosses it.
	float bare = smoothstep(0.0,0.6,mask.b*2.0)*(1.0-smoothstep(0.85,0.97,mask.r+mask.b));
	vec3 dye = cloth_tint.rgb;
	if (vest_enabled) {
		dye = mix(vest_tint.rgb,dye,smoothstep(0.30,0.45,dot(paint,vec3(0.2126,0.7152,0.0722))));
	}
	vec3 dyed = paint*dye;
	paint *= mix(vec3(1.0),bare_gain,bare);
	if (print_enabled) {
		dyed = solid ? variant_shorts.rgb*paint.r/0.937 : printed_fabric(paint);
	}
	vec2 thread = UV*(textile==1 ? 95.0 : 145.0);
	if (textile==3) { thread.x += thread.y; }
	float fade = 1.0-smoothstep(0.17,0.52,max(fwidth(thread.x),fwidth(thread.y)));
	vec2 fiber = sin(6.283185*thread);
	float grain = (fiber.x*fiber.y+0.35*fiber.x)*fade*weave_strength;
	float cloth_rough = textile==2 ? 0.62 : (textile==1 ? 0.89 : 0.81);
	ALBEDO = mix(paint,dyed,fabric)*(1.0+grain*(fabric+0.32*mask.r));
	METALLIC = mask.g*0.73;
	ROUGHNESS = clamp(mix(mix(mix(cloth_rough,0.45,mask.r),0.32,mask.g),0.91,rubber)+grain,0.23,1.0);
	SPECULAR = mix(0.31,0.49,mask.r);
	EMISSION = bounce(ALBEDO,dot(NORMAL,VIEW),0.88+1.75*mask.g);
}

