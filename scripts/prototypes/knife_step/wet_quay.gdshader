shader_type spatial;
render_mode cull_disabled;
#include "quay_contacts.gdshaderinc"
uniform sampler2D contacts : filter_linear_mipmap, repeat_disable, hint_default_white;
uniform sampler2D spill_map : filter_linear, repeat_disable;
uniform vec3 bank; // bank edge, top landing extent, ramp length

uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D bevels : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wear : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform sampler2D skyline : source_color, filter_linear_mipmap, repeat_disable;
uniform bool timber;
uniform vec2 bounds;
uniform float bridge_center;
uniform float half_width;
varying vec3 world;
varying vec3 surface;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	surface = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Project the two symmetric lanterns on each facing wall onto wet patches.
float lanterns(vec2 ray, vec2 wall, float spread) {
	vec2 delta = abs(abs(ray)-wall);
	return exp(-delta.x*2.7/spread-delta.y*0.46/spread);
}

// Project the canal's elevation atlas onto the film of rainwater.
vec3 window_light(vec3 ray) {
	vec2 side = sign(ray.xz);
	vec2 hit = (bounds-side*world.xz)/max(abs(ray.xz),vec2(0.001));
	bool end = hit.x < hit.y;
	float t = min(hit.x,hit.y);
	float clear = smoothstep(4.1,4.8,world.y+t*ray.y);
	float wall = end ? 2.0-side.x : 1.0+side.y;
	t += (end ? 2.6 : 5.4)/max(0.01,end ? abs(ray.x) : abs(ray.z));
	vec3 point = world+t*ray;
	float along = end ? side.x*point.z : -side.y*point.x;
	vec2 uv = vec2((wall+clamp(0.5+along/40.0,0.01,0.99))*0.25,point.y/20.0);
	vec3 light = textureLod(skyline,uv,2.65).rgb;
	return light*smoothstep(0.30,0.81,light.r)*clear;
}

void fragment() {
	vec3 n = normalize(surface);
	if (!timber && abs(n.y)<0.96) {
		// Ramp sides and slopes share vertices. Project on the actual face.
		n = normalize(cross(dFdx(world),dFdy(world)));
		if (dot(n,CAMERA_POSITION_WORLD-world)<0.0) { n = -n; }
	}
	bool top = n.y>0.6;
	vec2 plane = top ? world.xz : vec2(abs(n.x)>0.5 ? world.z : world.x,-world.y);
	vec2 uv = plane * vec2(0.235,0.28);
	vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
	float near_field = 1.0-smoothstep(4.0,13.0,distance(CAMERA_POSITION_WORLD,world));
	if (!timber && top) {
		float height = texture(bevels,uv).b-0.5;
		uv += (eye-n*dot(n,eye)).xz*vec2(0.235,0.28)*height*0.038*near_field/max(dot(n,eye),0.38);
	}
	vec2 slope = vec2(0.0);
	float joint = 1.0;
	float rain = texture(noise_map,plane*0.105).r;
	float patchiness = mix(texture(wear,uv).r,rain,0.68);
	float wet = 0.24+0.73*smoothstep(0.36,0.72,patchiness);
	vec3 color;
	if (timber && !top) {
		color = vec3(0.085,0.225,0.19);
		wet = 0.0;
	} else if (timber) {
		float board = floor(world.x/0.31+0.5);
		float local = world.x-board*0.31;
		float seed = fract(board*0.618+0.37);
		float bend = sin(3.2*world.z+seed*16.0)*0.008+0.03*rain;
		float grain = texture(noise_map,vec2((local+bend)*1.8+seed,world.z*0.069)).r;
		float fine = texture(noise_map,vec2(local*4.5+seed,world.z*0.38)).r-0.5;
		float fade = 1.0-smoothstep(0.012,0.105,fwidth(world.x));
		float rim = smoothstep(0.139,0.155,abs(local))*fade;
		float bevel = smoothstep(0.125,0.15,abs(local))*fade;
		color = mix(vec3(0.265,0.126,0.072),vec3(0.69,0.411,0.218),0.32*seed+0.64*grain);
		color *= (1.0-0.68*rim)*(1.0+0.27*fine);
		slope = vec2(0.23*(grain-0.5)+0.29*fine,0.06*(rain-seed))*fade;
		slope.x += sign(local)*(0.58*bevel+0.048*abs(local)/0.155*fade);
		slope.x += (seed-0.5)*0.036*fade;
		float bolt = length(vec2(local,abs(world.z-bridge_center)-half_width+0.20));
		float aa = max(fwidth(bolt),0.002);
		float stud = (1.0-smoothstep(0.021-aa,0.021+aa,bolt))*fade;
		color = mix(color,vec3(0.78,0.53,0.22),stud);
		slope = mix(slope,vec2(local,-sign(world.z-bridge_center)*(abs(world.z-bridge_center)-half_width+0.20))*30.0,stud);
		wet = (0.19+grain*0.42+0.52*wet+0.38*fine)*(1.0-rim);
	} else {
		vec3 sample_color = texture(stone,uv).rgb;
		color = sample_color*vec3(0.97,1.03,1.26);
		vec4 shape = texture(bevels,uv);
		slope = (texture(relief,uv).rg*2.0-1.0)*mix(0.65,0.36,wet);
		slope += (shape.rg-0.5)*vec2(1.45,-1.45);
		joint = mix(0.44,1.0,shape.a);
		color *= 1.0+0.36*(shape.b-0.5);
		wet *= joint*(1.0-0.58*smoothstep(0.18,0.60,length(slope)));
	}
	vec2 gap = max(bounds-abs(world.xz),vec2(0.0));
	vec2 enclosure = 1.0-0.60*exp(-gap*3.8);
	float visibility = joint*enclosure.x*enclosure.y;
	float below = 1.0-smoothstep(0.03,0.4,world.y);
	float inset = abs(world.z-bridge_center)-half_width;
	vec2 layout_uv = world.xz/(2.0*bounds)+0.5;
	vec3 spill = texture(spill_map,layout_uv).rgb;
	float ceiling = spill.b;
	if (!timber) {
		float distance_to_bank = length(max(vec2(bank.x-abs(world.x),abs(world.z)-bank.y-bank.z),vec2(0.0)));
		float contact = texture(contacts,layout_uv).r;
		contact *= 1.0-0.46*exp(-5.0*distance_to_bank);
		visibility *= mix(1.0,contact*(1.0-0.33*ceiling),below);
	} else if (top) {
		visibility *= 1.0-0.30*exp(-max(0.0,-inset-0.14)*18.0);
	}
	if (top) {
		visibility *= fighter_visibility(world);
	}
	wet = min(wet,1.0);
	ALBEDO = color*(1.0-0.29*wet)*visibility;
	AO = mix(1.0,visibility,0.62);
	ROUGHNESS = top ? mix(0.70,0.21,wet) : 0.82;
	if (top) {
		vec3 normal = normalize(n+vec3(slope.x,0.0,-slope.y));
		NORMAL = normalize(mat3(VIEW_MATRIX)*normal);
		vec3 reflected = reflect(-eye,normalize(n+vec3(slope.x,0.0,-slope.y)*(timber ? 0.52 : 0.26)));
		float height = max(3.75-world.y,0.0);
		vec2 ray = world.xz+reflected.xz*height/max(reflected.y,0.04);
		float spread = 1.0+0.22*height;
		float glow = lanterns(ray,vec2(4.5,bounds.y-1.0),spread)
			+ lanterns(ray.yx,vec2(4.5,bounds.x-1.0),spread);
		// Measured from the actual face: ramps seen from below are not grazing.
		float grazing = pow(1.0-clamp(dot(n,eye),0.0,1.0),3.0);
		vec3 indirect = vec3(0.31,0.165,0.055)*(spill.r+spill.g*below);
		indirect += vec3(0.013,0.024,0.057)*ceiling*below;
		vec3 sheen = vec3(1.0,0.59,0.21)*glow*1.18 + vec3(0.16,0.22,0.37)*grazing;
		sheen += window_light(reflected)*vec3(0.53,0.41,0.26)*(0.31+grazing);
		EMISSION = visibility*(indirect+wet*sheen*(1.0-0.5*ceiling*below));
	} else if (timber) {
		float pool = exp(-abs(inset)*2.8)*(0.5+0.5*cos(world.x*2.4166));
		EMISSION = vec3(0.026,0.073,0.069)+vec3(0.19,0.09,0.027)*pool*pool;
	}
}
