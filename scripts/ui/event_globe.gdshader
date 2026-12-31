shader_type spatial;
// The ring would draw a hard line across the map, so the globe takes no shadows.
render_mode diffuse_lambert_wrap, shadows_disabled;

uniform sampler2D map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mask : filter_linear, repeat_enable;
uniform vec4 glow : source_color = vec4(1.0, 0.83, 0.14, 1.0);
uniform vec4 edge : source_color = vec4(0.098, 0.173, 0.275, 1.0);
uniform vec4 rim : source_color = vec4(1.0, 0.96, 0.9, 1.0);
// Which event is lit, how much, and how far above its resting brightness.
uniform float chosen = 0.0;
uniform float lit = 0.0;
uniform float pulse = 0.0;
// Width of the turn covered by one frame, in map units.
uniform float smear = 0.0;
uniform vec3 pin = vec3(0.0, 0.0, 1.0);
uniform float pin_shadow = 0.0;
uniform float wave = 1.0;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	// Per-pixel coordinates avoid pinched triangles at the poles, and explicit
	// gradients keep the 180 degree meridian from picking the smallest mipmap.
	vec3 n = normalize(local);
	vec2 uv = vec2(atan(n.x, n.z)/TAU+0.5, acos(clamp(n.y, -1.0, 1.0))/PI);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	dx.x -= round(dx.x);
	dy.x -= round(dy.x);
	dx = clamp(dx*0.8, vec2(-0.004), vec2(0.004));
	dy = clamp(dy*0.8, vec2(-0.004), vec2(0.004));
	// Filtering must not wrap from one pole to the other.
	uv.y = clamp(uv.y, 0.008, 0.992);
	vec3 color;
	if (smear > 0.0005) {
		color = vec3(0.0);
		vec2 wide = vec2(max(abs(dx.x), smear*0.17), dx.y);
		for (int i = 0; i < 6; i++) {
			color += textureGrad(map, uv+vec2((float(i)-2.5)/6.0*smear, 0.0), wide, dy).rgb;
		}
		color /= 6.0;
	} else {
		color = textureGrad(map, uv, dx, dy).rgb;
	}

	float narrow = max(length(n.xz), 0.05);
	vec3 east = vec3(n.z, 0.0, -n.x)/narrow;
	vec3 north = cross(n, east);
	vec2 texel = vec2(0.0007/narrow, 0.0014);
	float height = textureGrad(map, uv, dx, dy).a;
	float slope_x = textureGrad(map, uv+vec2(texel.x, 0.0), dx, dy).a-height;
	float slope_y = textureGrad(map, uv-vec2(0.0, texel.y), dx, dy).a-height;
	vec3 bumped = normalize(n-(east*slope_x+north*slope_y)*0.9*(1.0-smoothstep(0.0, 0.01, smear)));

	float light = 0.0;
	if (lit > 0.0) {
		vec2 field = texture(mask, uv).rg;
		float inside = (field.r-0.5)*5.0;
		float own = 1.0-step(0.3, abs(field.g*5.1-chosen));
		float soft = max(fwidth(inside), 0.04)*0.75;
		color = mix(color, color*0.62+vec3(0.02, 0.05, 0.09), lit*0.4);
		// The outline grows outwards, so thin countries keep their full width.
		float outer = own*smoothstep(-0.95-soft, -0.95+soft, inside);
		float inner = own*smoothstep(-0.42-soft, -0.42+soft, inside);
		float fill = own*smoothstep(-0.05-soft, -0.05+soft, inside);
		color = mix(color, edge.rgb, outer*lit);
		color = mix(color, rim.rgb, inner*lit);
		color = mix(color, glow.rgb, fill*lit);
		light = inner*lit*(0.06+pulse*0.6);
	}
	float reach = distance(n, pin);
	color *= 1.0-0.36*pin_shadow*(1.0-smoothstep(0.01, 0.06, reach));
	float ring = 1.0-smoothstep(0.0, 0.028, abs(reach-0.08-wave*0.62));
	color = mix(color, rim.rgb, ring*(1.0-wave)*0.85);

	ALBEDO = color*0.86;
	EMISSION = color*(0.2+light);
	NORMAL = normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(bumped, 0.0)).xyz);
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
}
