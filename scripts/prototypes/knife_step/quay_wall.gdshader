shader_type spatial;
uniform sampler2D brick : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D height_map : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cavity : repeat_enable, filter_linear_mipmap;
uniform sampler2D roughness : repeat_enable, filter_linear_mipmap;
uniform vec2 bounds;
uniform vec3 bank; // deck height, top landing extent, ramp length
varying vec3 world;
varying vec3 axis;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	axis = MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment() {
	bool end = abs(axis.x)>0.5;
	float along = end ? world.z : world.x;
	vec2 uv = vec2(along,-world.y)*0.195;
	vec3 across = end ? vec3(0,0,1) : vec3(1,0,0);
	vec3 view = normalize(CAMERA_POSITION_WORLD-world);
	float detail = 1.0-smoothstep(3.0,14.0,distance(CAMERA_POSITION_WORLD,world));
	vec2 step_uv = vec2(dot(view,across),-view.y)*0.195*0.048*detail/max(dot(view,axis),0.36);
	float h = texture(height_map,uv).r;
	vec2 bevel = vec2(0.0);
	// Skip height taps where the existing distance fade is already zero.
	vec2 probe = uv+step_uv*(h-0.78);
	vec2 dx = dFdx(probe);
	vec2 dy = dFdy(probe);
	if (detail > 0.0) {
		h = mix(h,textureGrad(height_map,probe,dx,dy).r,0.5);
		uv += step_uv*(h-0.78);
	}
	vec3 clay = texture(brick,uv).rgb*vec3(0.62,0.53,0.56);
	vec2 bump = texture(normal_map,uv).rg*2.0-1.0;
	vec2 du = vec2(0.0025,0.0);
	dx = dFdx(uv);
	dy = dFdy(uv);
	if (detail > 0.0) {
		bevel = vec2(textureGrad(height_map,uv-du,dx,dy).r-textureGrad(height_map,uv+du,dx,dy).r,
			textureGrad(height_map,uv+du.yx,dx,dy).r-textureGrad(height_map,uv-du.yx,dx,dy).r);
	}
	bump = bump*0.76+bevel*0.78*detail;
	NORMAL = normalize(mat3(VIEW_MATRIX)*(axis+across*bump.x+vec3(0,bump.y,0)));
	float floor_y = end ? bank.x*clamp(1.0-(abs(along)-bank.y)/bank.z,0.0,1.0) : 0.0;
	float base = max(0.0,world.y-max(0.77,floor_y));
	float corner = max(0.0,(end ? bounds.y : bounds.x)-abs(along));
	float trim = max(0.0,4.38-world.y);
	float visibility = (1.0-0.52*exp(-base*4.3))*(1.0-0.55*exp(-corner*1.85))*(1.0-0.42*exp(-trim*7.0));
	// Contact along the projecting piers and the curved drain surround.
	float pier = abs(along-clamp(round(along/4.5),-2.0,2.0)*4.5);
	float clearance = max(pier-0.17,0.0);
	if (!end && abs(along)<2.25) {
		float arch = length(vec2(along,max(world.y-0.94,0.0)))-1.60;
		clearance = min(max(0.0,arch),length(vec2(clearance,max(2.6-world.y,0.0))));
	}
	visibility *= 1.0-0.43*exp(-clearance*9.0);
	float joint = texture(cavity,uv).r*(1.0-0.32*detail*(1.0-smoothstep(0.18,0.65,h)));
	ALBEDO = clay*visibility*mix(0.78,1.0,joint);
	AO = visibility*joint;
	ROUGHNESS = 0.77*texture(roughness,uv).r;
	// Diffuse spill around the brackets, with a smaller cool return from below.
	vec2 lamp = vec2(abs(along)-4.5,world.y-3.8);
	vec2 spill = lamp*vec2(0.85,0.56);
	float amber = exp(-dot(lamp,lamp)*1.35)+0.62*exp(-dot(spill,spill));
	EMISSION = visibility*mix(0.35,1.0,joint)*(vec3(0.34,0.18,0.046)*amber+vec3(0.026,0.039,0.08)*exp(-base));
}
