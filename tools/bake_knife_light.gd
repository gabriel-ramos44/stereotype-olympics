extends SceneTree
## Run with Godot --rendering-method gl_compatibility --script tools/bake_knife_light.gd.
## Rebuild after changing the quay dimensions or the weather noise.
const OUT := "res://assets/environment/knife_step/"
const Layout = preload("res://scripts/prototypes/knife_step/blockout.gd")
const CLOUDS := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
// Integrate density through a shallow cloud bank, from its base to its crown.
vec4 cloud_bank(vec3 ray) {
	vec4 layer = vec4(0.0);
	vec2 uv = ray.xz * vec2(0.27,0.21) / (ray.y+0.12);
	vec3 shade = vec3(0.135,0.13,0.285);
	vec3 light = mix(vec3(1.0,0.53,0.46),vec3(0.35,0.32,0.59),smoothstep(0.18,0.74,ray.y));
	float lod = 1.0-smoothstep(0.14,0.54,ray.y);
	for (int i=0; i<10; i++) {
		float t = (float(i)+0.5)*0.1;
		vec2 p = uv*(1.0+0.14*t);
		float mass = textureLod(weather,p,lod).r;
		float folds = textureLod(weather,p*2.9+vec2(0.04,-0.07)*t,1.0+lod).r;
		float density = mass*0.77+folds*0.23-0.506-0.58*(t-0.4)*(t-0.4);
		float opacity = smoothstep(0.0,0.14,density)*0.48;
		float sunward = textureLod(weather,p+vec2(-0.026,0.016),lod).r;
		float glow = clamp(0.30+0.68*t+(mass-sunward)*1.55-density*2.1,0.0,1.0);
		float weight = (1.0-layer.a)*opacity;
		layer += vec4(mix(shade,light,glow),1.0)*weight;
	}
	return layer;
}

void fragment() {
	float az = (UV.x-0.5)*TAU;
	float el = UV.y*PI*0.5;
	vec3 ray = vec3(cos(az)*cos(el),sin(el),sin(az)*cos(el));
	COLOR = cloud_bank(ray)*smoothstep(0.06,0.19,ray.y)*(1.0-0.32*smoothstep(0.3,0.85,ray.y));
}
"""
const SPILL := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform vec2 bounds;
uniform vec2 bridge;
void fragment() {
	vec2 p = (UV*2.0-1.0)*bounds;
	vec2 gap = bounds-abs(p);
	float wall = min(gap.x,gap.y);
	float inset = abs(p.y-bridge.x)-bridge.y;
	float ceiling = 1.0-smoothstep(-0.9,1.6,inset);
	float amber = exp(-0.55*wall-0.35*min(abs(abs(p.x)-4.5)+gap.y,abs(abs(p.y)-4.5)+gap.x));
	float wash = exp(-abs(inset)*1.5)*(0.65+0.35*cos(p.x*2.4166));
	vec2 pool = vec2(abs(abs(p.x)-4.5),gap.y-1.0);
	float spill = exp(-dot(pool,pool)*0.17);
	COLOR = vec4(amber,0.44*wash+0.47*spill,ceiling,1.0);
}
"""

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.016
	noise.fractal_octaves = 5
	var weather := NoiseTexture2D.new()
	weather.seamless = true
	weather.noise = noise
	await weather.changed
	await bake("cloud_bank",Vector2i(4096,1024),CLOUDS,{"weather":weather})
	await bake("quay_spill",Vector2i(512,512),SPILL,{"bounds":Layout.HALF_SIZE,
		"bridge":Vector2(Layout.BRIDGE_Z,Layout.BRIDGE_WIDTH*0.5)})
	quit()

func bake(asset: String, dimensions: Vector2i, code: String, params: Dictionary) -> void:
	var view := SubViewport.new()
	view.size = dimensions
	view.disable_3d = true
	view.transparent_bg = true
	root.add_child(view)
	var rect := ColorRect.new()
	rect.size = dimensions
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = code
	for key in params:
		mat.set_shader_parameter(key,params[key])
	rect.material = mat
	view.add_child(rect)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	if asset == "quay_spill":
		image.convert(Image.FORMAT_RGB8)
	var error := ResourceSaver.save(ImageTexture.create_from_image(image),OUT+asset+".res",ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error(asset + ": " + error_string(error))
		quit(error)
		await process_frame
	view.queue_free()
