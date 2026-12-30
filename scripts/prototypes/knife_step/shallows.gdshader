shader_type spatial;
render_mode unshaded;
#include "quay_contacts.gdshaderinc"

varying vec3 world;
uniform vec2 bounds;
uniform vec4 bridge; // centre Z, half-width, underside height, half-span
uniform sampler2D skyline : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float lamp(vec2 hit, vec2 position) {
	vec2 delta = abs(hit-position);
	return exp(-dot(delta,vec2(2.2,0.72)))+0.9*exp(-dot(delta,vec2(6.0,2.6)));
}

void fragment() {
	vec3 eye = normalize(CAMERA_POSITION_WORLD-world);
	vec2 p = world.xz;
	// Cross currents with different wavelengths break up the reflected skyline.
	vec2 flow = vec2(0.017,-0.068)*TIME;
	float swell = texture(ripples,p*vec2(0.13,0.21)+flow*0.37).r-0.5;
	float wave = texture(ripples,p*vec2(0.19,0.65)+flow+swell*0.11).r-0.5;
	float chop = texture(ripples,p*vec2(0.54,1.23)-flow*1.3+wave*0.07).r-0.5;
	vec2 tilt = vec2(swell*0.115+chop*0.075,wave*0.19+chop*0.11);
	vec3 ray = reflect(-eye,normalize(vec3(tilt.x,1.0,tilt.y)));
	vec2 side = sign(ray.xz);
	vec2 distance_to_wall = (bounds-side*p)/max(abs(ray.xz),vec2(0.001));
	bool east_west = distance_to_wall.x < distance_to_wall.y;
	float distance_hit = min(distance_to_wall.x,distance_to_wall.y);
	float wall = east_west ? 2.0-side.x : 1.0+side.y;
	float along = east_west ? side.x*p.y : -side.y*p.x;
	float dx = east_west ? side.x*ray.z : -side.y*ray.x;
	float hit = along+distance_hit*dx;
	float height = world.y+max(ray.y,0.0)*distance_hit;
	float setback = (east_west ? 2.6 : 5.4)/max(0.01,east_west ? abs(ray.x) : abs(ray.z));
	vec2 facade = vec2(hit+dx*setback,height+ray.y*setback);
	vec2 uv = vec2((wall+clamp(0.5+facade.x/40.0,0.002,0.998))*0.25,facade.y/20.0);
	vec4 building = textureLod(skyline,uv,1.2);
	vec3 sky = mix(vec3(0.51,0.46,0.73),vec3(0.08,0.19,0.39),smoothstep(0.23,0.96,ray.y));
	vec3 mirror = mix(vec3(0.075,0.12,0.22),mix(sky,building.rgb,building.a),smoothstep(4.2,4.7,height));
	vec2 wall_hit = vec2(abs(hit),height);
	float lights = lamp(wall_hit,vec2(4.5,3.8))+lamp(wall_hit,vec2(8.0,6.3));
	// Replace the skyline where the ray intersects the underside of the bridge.
	vec2 under = p+ray.xz*(bridge.z-world.y)/max(ray.y,0.01);
	float shade = (1.0-smoothstep(bridge.y-0.12,bridge.y,abs(under.y-bridge.x)))
		* (1.0-smoothstep(bridge.w-0.25,bridge.w,abs(under.x)))*step(bridge.z,height);
	mirror = mix(mirror,vec3(0.04,0.085,0.15),shade);
	float edge_z = bridge.x+sign(p.y-bridge.x)*bridge.y;
	float t = (edge_z-p.y)/max(abs(ray.z),0.001)*sign(ray.z);
	float bulb = abs(mod(p.x+t*ray.x+1.3,2.6)-1.3);
	bulb += max(0.0,abs(p.x+t*ray.x)-7.8);
	lights = lights*(1.0-shade)+step(0.0,t)*step(t,distance_hit)*exp(-3.9*bulb-1.6*abs(world.y+ray.y*t-bridge.z));
	float fresnel = 0.42+0.56*pow(1.0-max(eye.y,0.0),2.0);
	vec3 water = mix(vec3(0.018,0.20,0.275),mirror,fresnel);
	// A low, broken sheen keeps the current visible against the dark drains.
	float crest = smoothstep(0.025,0.28,wave+0.6*chop);
	float recess = 1.0-smoothstep(1.4,4.6,height);
	water += vec3(0.10,0.20,0.29)*(0.13+crest)*(0.36+recess);
	lights += recess*crest*exp(-0.68*abs(wall_hit.x-4.5))*0.78;
	if (!east_west) {
		float grate = exp(-3.5*abs(wall_hit.x-0.52)-height*0.85);
		lights += grate*(0.55+crest)*smoothstep(0.0,0.06,ray.y);
	}
	water += vec3(1.0,0.62,0.22)*lights*(0.92+chop);
	water += vec3(0.15,0.24,0.32)*smoothstep(0.17,0.36,wave+chop);
	float bank = smoothstep(1.19,1.35,abs(p.x));
	water = water*(1.0-0.5*bank)+vec3(0.12,0.24,0.31)*bank*smoothstep(0.0,0.25,wave);
	ALBEDO = (water*0.72/(1.0+water*0.36))*mix(1.0,fighter_visibility(world),0.72);
}
