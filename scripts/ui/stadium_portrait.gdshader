shader_type spatial;
#define STADIUM_PORTRAIT
#include "res://scripts/characters/appearance_layers.gdshaderinc"
#include "res://scripts/characters/daylight.gdshaderinc"
#include "res://scripts/characters/variant_print.gdshaderinc"

uniform float fabric_sheen = 0.08;
uniform vec3 fabric_tint : source_color = vec3(1.0);
uniform bool gold_trim = false;
uniform int garment_cut : hint_enum("Default", "Suit", "Beach", "Open collar") = 0;
uniform bool use_detail = false;
uniform sampler2D outfit_detail : filter_linear_mipmap, repeat_disable;
varying float fabric;
varying float leather;
// Shared body UVs. Compare against the clean cheek to cover both dark and fair hair.
varying float hair;
varying float skin;
varying float trim;
varying float strand;
varying float tissue;
varying float face_skin;
varying float polish;
varying float cavity;

void fragment() {
	float cloth, features;
	vec3 paint = appearance_color(UV, cloth, features);
	vec2 face = (UV - face_rect.xy) / face_rect.zw;
	vec3 cheek = texture(clean_face_texture, face_rect.xy + face_rect.zw * vec2(0.25, 0.60)).rgb;
	// UV2 stores absolute lateral distance and height in the shared bind pose.
	if (garment_cut == 2) {
		float arm = step(1.97, UV2.y) * step(0.55, UV2.x);
		float legs = 1.0 - smoothstep(1.485, 1.496, UV2.y);
		float exposed = max(arm * smoothstep(0.756,0.77,UV2.x),
			legs * (1.0-smoothstep(0.84,0.857,UV2.y)));
		vec2 collar = UV * 1254.0 - vec2(375.0, 899.0);
		float opening = 1.0 - smoothstep(0.90,1.0,length(collar/vec2(32.0,45.0)));
		exposed = max(exposed,opening);
		float hem = smoothstep(0.855,0.865,UV2.y)*(1.0-smoothstep(0.92,0.93,UV2.y));
		float crease = sin(32.0*UV2.x+4.0*sin(6.0*UV2.y));
		vec3 linen = vec3(0.92,0.755,0.545) * (0.97+0.055*crease+0.08*hem);
		paint = mix(paint,linen,legs);
		float cuff = arm*smoothstep(0.684,0.695,UV2.x);
		paint = mix(paint, vec3(0.045,0.65,0.67), 0.44*cuff);
		paint *= 1.0-0.25*arm*exp(-abs(UV2.x-0.694)*100.0)
			-0.26*exp(-abs(UV2.y-1.48)*49.0)-0.16*exp(-abs(UV2.y-0.838)*52.0);
		paint = mix(paint,cheek*(1.0-0.21*opening),exposed);
		cloth = mix(cloth,1.0,legs)*(1.0-exposed);
	} else if (garment_cut == 3) {
		// The painted neckline is opaque. Reveal skin down to the first button.
		vec2 collar = UV * 1254.0 - vec2(375.0, 906.0);
		float opening = 1.0 - smoothstep(0.93, 1.0, abs(collar.x)/38.0 + max(collar.y,0.0)/51.0);
		opening *= smoothstep(-18.0, -10.0, collar.y) * (1.0 - smoothstep(0.105, 0.13, UV2.x));
		paint = mix(paint, cheek * 0.88, opening);
		cloth *= 1.0 - opening;
	} else if (garment_cut == 1) {
		float lapel = 1.0-smoothstep(0.0,0.115,abs(UV2.y-1.81-2.65*UV2.x));
		paint *= 1.0+cloth*lapel*0.28;
		// Rounded jacket fronts rise slightly towards the center button.
		float hem = UV2.y - 1.455 - 0.095*(1.0-smoothstep(0.0,0.16,UV2.x));
		float edge = 1.0-smoothstep(0.0,0.025,abs(hem-0.018));
		float below = 1.0-smoothstep(0.0,0.068,abs(hem+0.034));
		paint *= 1.0 + cloth*(0.17*edge - 0.42*below);
	}
	// Folded binding crosses UV islands, so use its own continuous coordinates.
	float binding = 1.0-step(0.05,COLOR.b);
	if (binding > 0.5) {
		float piping = 1.0-smoothstep(0.045,0.105,abs(COLOR.r-0.32));
		paint = gold_trim ? mix(vec3(0.88,0.36,0.035),vec3(1.0,0.8,0.22),piping)
			: mix(vec3(0.045,0.52,0.56),vec3(0.24,0.72,0.71),piping*0.55);
		if (garment_cut == 1) {
			paint = mix(vec3(0.08,0.07,0.09),vec3(0.95,0.92,0.88),smoothstep(0.39,0.48,COLOR.r));
		}
		cloth = 1.0;
	}
	float scalp = step(UV.x, 0.624) * (1.0 - smoothstep(0.22, 0.31, UV.y));
	float hairline = smoothstep(0.09, 0.22, distance(texture(skin_texture, UV).rgb, cheek));
	hair = scalp * max(hairline, 1.0 - smoothstep(0.10, 0.16, UV.y));
	skin = (1.0 - hair) * (1.0 - cloth) * (1.0 - features);
	trim = gold_trim ? cloth * smoothstep(0.64, 0.9, paint.r)
		* smoothstep(0.49, 0.76, paint.g) * smoothstep(0.10, 0.29, paint.g - paint.b) : 0.0;
	fabric = (cloth - trim) * smoothstep(0.47, 0.48, UV.y);
	if (variant_fabric.a > 0.0) {
		vec3 dye = printed_fabric(paint);
		dye = mix(dye,variant_shorts.rgb*paint.r/0.92,variant_shorts.a*step(UV2.y,1.485));
		paint = mix(paint,dye,fabric);
	}
	paint *= mix(vec3(1.0), fabric_tint, fabric);
	// Only the two shoe islands, excluding bare feet and gold piping.
	float shoe = (cloth - trim) * step(0.625, UV.x) * step(UV.x, 0.805) * step(UV.y, 0.51);
	leather = shoe * smoothstep(0.16, 0.22, COLOR.a);
	float welt = 1.0 - smoothstep(0.012, 0.036, abs(COLOR.a - 0.17));
	paint = mix(paint, vec3(0.105, 0.076, 0.066) + welt * vec3(0.16, 0.10, 0.06), shoe - leather);
	// Folds gather toward the side seams. Filter the weave at menu distance.
	if (!use_detail) {
		float side = abs(UV.x - 0.3125);
		float seam = 1.0 - smoothstep(0.0, 0.105, abs(side - 0.14));
		float drape = UV.y + 1.8 * side * side + 0.014 * sin(34.0 * side);
		float folds = sin(94.0 * drape) + 0.45 * sin(141.0 * drape + 1.2);
		float gather = exp(-abs(UV2.y - 1.68) * 6.0);
		folds *= 0.55 + 1.6 * gather;
		paint *= 1.0 + fabric * 0.084 * seam * folds;
	}
	vec2 weave_uv = UV * 2600.0;
	vec2 thread = sin(weave_uv);
	vec2 footprint = fwidth(weave_uv);
	float weave = thread.x * thread.y * (1.0 - smoothstep(1.2, 3.0, max(footprint.x, footprint.y)));
	paint *= 1.0 + fabric * 0.036 * weave;

	// Keep highlights on the painted locks instead of flattening the dark hair.
	float value = dot(paint, vec3(0.299, 0.587, 0.114));
	strand = smoothstep(0.035, 0.25, value) * (1.0 - 0.8 * smoothstep(0.4, 0.9, value));
	// Some outfits are baked into the base texture. Match bare skin to each
	// character's own complexion, keeping the mouth and other ink intact.
	float chin = smoothstep(0.277, 0.288, UV.y) * (1.0 - smoothstep(0.31, 0.36, UV.y))
		* (1.0 - smoothstep(0.08, 0.106, abs(UV.x - 0.313)));
	paint = mix(paint, cheek, 0.76 * chin * skin);
	if (UV2.x > 1.48 && UV2.y > 2.0) {
		paint *= mix(1.0, COLOR.r, skin);
	}
	tissue = skin * (1.0 - smoothstep(0.14, 0.36, distance(paint, cheek)));
	vec2 cheeks = (vec2(abs(face.x - 0.5), face.y) - vec2(0.415, 0.63)) * vec2(4.3, 5.7);
	float blush = exp(-dot(cheeks, cheeks)) * tissue;
	vec2 ears = (vec2(abs(UV.x - 0.313), UV.y) - vec2(0.13, 0.235)) * vec2(34.0, 31.0);
	float ear = 1.0 - smoothstep(0.22, 1.0, dot(ears, ears));
	vec2 nose = (face - vec2(0.5, 0.575)) * vec2(9.0, 12.0);
	float warmth = blush + tissue * (0.65 * ear + 0.36 * exp(-dot(nose, nose)));
	paint *= mix(vec3(1.0), vec3(1.065, 0.93, 0.92), warmth);
	vec2 eye = vec2(fract(face.x * 2.0) - 0.45, face.y - 0.35) * vec2(21.0, 32.0);
	float glint = exp(-dot(eye, eye)) * features;
	// A broad softbox over the camera lifts the face without washing out the edges.
	float softbox = smoothstep(-0.3, 1.0, dot(NORMAL, normalize(vec3(-0.25, 0.45, 0.86))));
	float jaw = smoothstep(0.25, 0.36, UV.y) * (1.0 - smoothstep(0.40, 0.48, UV.y)) * step(UV.x, 0.624);
	float highlight = smoothstep(0.45, 0.90, value);
	float up = dot(NORMAL, VIEW_MATRIX[1].xyz);
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float rim = grazing * smoothstep(-0.55, 0.9, dot(NORMAL, normalize(vec3(-0.75, 0.65, 0.0))));
	// Hemispheric fill, with a neutral horizon and warm light from the ground.
	vec3 hemisphere = mix(vec3(1.0,0.96,0.94), vec3(0.80,0.90,1.0), max(up,0.0));
	float fair = smoothstep(0.47,0.79,value) * tissue;
	// Keep the stronger highlight protection on exposed limbs. Use the
	// clean cheek sample so the face response stays stable during blinks.
	face_skin = tissue * (1.0-smoothstep(0.35,0.45,UV.y)) * step(UV.x,0.624);
	float complexion = dot(cheek, vec3(0.299,0.587,0.114));
	float light_skin = smoothstep(0.43,0.76,complexion);
	fair *= 1.0 - 0.86 * face_skin;
	paint *= mix(vec3(1.0),vec3(1.0,0.93,1.02),fair);
	vec3 fill = paint * hemisphere * (0.16 + 0.20 * skin);
	fill += reflected_ground(paint,up) * (1.14 * fabric + 0.66 * skin);
	// Keep broad fill in shadow, reserving headroom for direct light.
	fill += vec3(1.0,0.89,0.84) * softbox * (0.095 * skin + 0.035 * hair);
	EMISSION = fill * (1.0 - 0.25 * fair) + vec3(glint * 0.31);
	// Lift front-facing midtones without increasing the sunlit edges.
	float frontal = max(dot(NORMAL, VIEW), 0.0);
	vec3 portrait_fill = mix(vec3(0.185,0.29,0.185),vec3(0.33,0.35,0.31),light_skin);
	EMISSION += tissue * frontal * frontal * paint * mix(vec3(0.23,0.21,0.20),portrait_fill,face_skin);
	EMISSION += rim * vec3(1.0,0.88,0.78) * (0.44 * hair + 0.095 * (1.0-hair)) * (1.0 - 0.55 * fair - 0.28 * face_skin);
	EMISSION += fabric * vec3(0.82,0.89,1.0) * (0.085 * grazing + 0.025 * softbox);
	EMISSION += trim * vec3(1.0,0.78,0.24) * (0.13 + 0.11 * softbox);
	// Local red transmission, concentrated on the ears and silhouette.
	EMISSION += tissue * vec3(1.0,0.33,0.22) * (rim * 0.14 + ear * 0.065 + 0.025 * grazing);
	if (indoor) {
		// Cool window fill on dark jackets under the warm ceiling lamps.
		EMISSION *= mix(vec3(1.0),vec3(0.88,0.975,1.02),tissue);
		// Warm ceiling bounce and broad window fill around the silhouette.
		float wrap = 1.0 - frontal;
		EMISSION += paint * vec3(.121,.087,.071) * (tissue + .7*fabric);
		EMISSION += vec3(.112,.088,.07)*wrap*wrap*(.38+.62*up);
		EMISSION += vec3(0.76,0.89,1.0) * fabric * (0.046 + 0.048*softbox);
	}
	ALBEDO = paint * (0.88 + 0.095 * up - 0.10 * jaw) * (1.0 - highlight * (0.12 + 0.12 * hair + 0.21 * skin - 0.25 * face_skin));
	ROUGHNESS = 0.88 - 0.24 * skin - 0.43 * hair - 0.57 * trim;
	polish = 0.0;
	cavity = 1.0;
	if (use_detail) {
		// Linear RG tangent normal, B cavity visibility, A roughness.
		vec4 detail = texture(outfit_detail, UV);
		float mask = cloth * smoothstep(0.47, 0.48, UV.y) * (1.0-binding);
		vec2 slope = (detail.rg * 2.0 - 1.0) * mask;
		if (indoor) { slope *= .69; }
		vec3 bump = TANGENT * slope.x + BINORMAL * slope.y;
		NORMAL = normalize(NORMAL * sqrt(max(0.01, 1.0-dot(slope,slope))) + bump);
		cavity = mix(1.0, detail.b, mask);
		ALBEDO *= cavity;
		EMISSION *= cavity * cavity;
		ROUGHNESS = mix(ROUGHNESS,detail.a,mask);
		polish = mask * (1.0-smoothstep(0.34,0.59,detail.a));
	}
	// Green stores bind-space visibility. Leave direct sunlight independent.
	AO = COLOR.g;
	ALBEDO *= body_exposure;
	EMISSION *= COLOR.g;
	SPECULAR = 0.15;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float wrap = 0.12 + 0.27 * skin + 0.23 * tissue + 0.18 * fabric;
	float diffuse = max((facing + wrap) / (1.0 + wrap), 0.0);
	// Fade to the ambient fill at grazing incidence on Compatibility.
	diffuse *= smoothstep(-wrap, 0.22, facing);
	diffuse = mix(diffuse, smoothstep(-0.85,1.15,facing),face_skin);
	// Preserve detail on bright skin and embroidery in overlapping lights.
	float peak = max(diffuse - 0.35, 0.0);
	diffuse -= peak * peak * (0.74 * skin + 0.48 * trim);
	diffuse *= 1.0 - 0.20 * skin - 0.02 * face_skin;
	vec3 bounce = mix(vec3(1.0), vec3(1.0, 0.85, 0.72), (skin - 0.6 * face_skin) * (1.0 - diffuse));
	if (indoor) {
		// Broad overhead diffusers soften the terminator on skin and cloth.
		float broad = smoothstep(-.82,1.24,facing);
		diffuse = mix(diffuse, broad*(.90-.29*skin),.42*fabric+.48*skin);
		bounce = mix(bounce, vec3(1.0), 0.72);
	}
	vec3 soft_shadow = daylight_shadow(ATTENUATION, 0.24 * skin + 0.11 * face_skin + 0.22 * hair + 0.05 * fabric, tissue);
	DIFFUSE_LIGHT += bounce * diffuse * LIGHT_COLOR * soft_shadow / PI;
	vec3 half_dir = normalize(LIGHT + VIEW);
	float power = 13.0 + 18.0 * hair + 48.0 * trim + fabric * (96.0 * fabric_sheen - 7.0);
	if (use_detail) {
		power = mix(power, 8.0 + 96.0 * (1.0-ROUGHNESS)*(1.0-ROUGHNESS), fabric);
	}
	float spec = pow(max(dot(NORMAL, half_dir), 0.0), power);
	float sheen = 0.014 + 0.035 * skin + 0.032 * tissue + (0.023 + 0.20 * strand) * hair + 0.56 * trim;
	sheen += fabric * (fabric_sheen * 0.50 + 0.12 * polish) + leather * 0.32;
	float reflection = cavity * mix(ATTENUATION, 1.0, 0.19 * tissue + 0.13 * fabric + 0.21 * trim + 0.25 * leather);
	// Backlit edges follow the actual sun and disappear behind occluders.
	float edge = daylight_edge(NORMAL, VIEW, LIGHT, ATTENUATION);
	float satin = pow(max(dot(NORMAL,half_dir),0.0),32.0);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * cavity * (
		edge * (vec3(1.0,0.74,0.57) * tissue * 0.24 + vec3(0.53,0.45,0.39) * fabric)
		+ satin * ATTENUATION * (0.038 * tissue + 0.22 * polish + 0.24 * trim));
	SPECULAR_LIGHT += mix(vec3(1.0), vec3(1.0, 0.76, 0.28), trim)
		* spec * sheen * LIGHT_COLOR * reflection / PI;
}
