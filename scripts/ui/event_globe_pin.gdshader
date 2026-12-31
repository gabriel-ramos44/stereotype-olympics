shader_type spatial;
render_mode diffuse_lambert;

// Five padded cells: 192 pixels of flag inside 224.
uniform sampler2D flags : source_color, filter_linear_mipmap, repeat_disable;

varying float flag;

void vertex() {
	flag = INSTANCE_CUSTOM.r;
	UV = vec2((flag+(UV.x*192.0+16.0)/224.0)/5.0, (UV.y*192.0+16.0)/224.0);
}

void fragment() {
	vec3 color = mix(texture(flags, UV).rgb, COLOR.rgb, step(0.5, COLOR.a));
	ALBEDO = color;
	EMISSION = color*0.24;
	ROUGHNESS = 0.7;
	SPECULAR = 0.25;
}
