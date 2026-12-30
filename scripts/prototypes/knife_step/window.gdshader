shader_type spatial;
render_mode unshaded;

uniform bool lit;
uniform float warmth;
varying float room;
varying vec2 pane_uv;

void vertex() {
	// Use the whole gradient on each face, independent of the BoxMesh atlas.
	vec3 corner = sign(VERTEX)*0.5+0.5;
	pane_uv = vec2(abs(NORMAL.x)>0.5 ? corner.z : corner.x,1.0-corner.y);
	room = fract(dot(MODEL_MATRIX[3].xyz,vec3(0.33,0.73,0.19)));
}

void fragment() {
	vec2 pane = abs(pane_uv-0.5)*2.0;
	float edge = smoothstep(0.65,1.0,max(pane.x,pane.y));
	float stripe = smoothstep(0.09,0.20,abs(pane_uv.x+pane_uv.y*0.41-room));
	vec3 glass = mix(vec3(0.23,0.31,0.48),vec3(0.085,0.12,0.23),pane_uv.y);
	if (lit) {
		vec2 lamp = vec2((pane_uv.x-0.35-room*0.3)*0.85,pane_uv.y-0.42);
		float falloff = smoothstep(0.08,0.94,length(lamp)+warmth*0.22);
		glass = mix(vec3(1.0,0.97,0.72),vec3(0.94,0.38,0.105),falloff);
	}
	ALBEDO = glass*(1.0-edge*0.17)+vec3(0.07,0.08,0.12)*(1.0-stripe);
}
