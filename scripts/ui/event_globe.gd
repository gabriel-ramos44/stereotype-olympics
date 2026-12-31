extends Node3D
## Shows the draw of the next event. The caller decides the result.
## Every pose is a function of the arguments and the elapsed time.
signal landed(event: int)

const COUNTRY_COUNT := 5
const SPIN_TIME := 3.3
const LAND_TIME := 3.7
const TOTAL_TIME := 4.5
const DROP_TIME := 0.42
const JOIN_TIME := 0.7
const MAP = preload("res://assets/environment/event_globe/map.res")
const MASK = preload("res://assets/environment/event_globe/mask.res")
const FLAGS = preload("res://assets/environment/event_globe/flags.res")
const STAND = preload("res://assets/environment/event_globe/stand.res")
const PIN = preload("res://assets/environment/event_globe/pin.res")
# Longitude and latitude under each pin: Japan, India, Australia, Vietnam, UK.
const PLACES := [Vector2(138.4,36.2), Vector2(79.0,22.6), Vector2(134.0,-25.0), Vector2(108.1,14.2), Vector2(-1.6,52.7)]
const IDLE := Vector2(-1.15, 0.30)
# Height of the chosen country above the middle, as an angle.
const RAISE := 0.10
const PLAYED_SCALE := 0.5

var globe := MeshInstance3D.new()
var pins := MultiMesh.new()
var surface := ShaderMaterial.new()
var turn := IDLE
var join := Vector2.ZERO
var played: Array[int] = []
var current := -1
var draw_seed := 0
var elapsed := TOTAL_TIME
var shrinking := -1

func _init() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 80
	sphere.rings = 40
	surface.shader = preload("res://scripts/ui/event_globe.gdshader")
	surface.set_shader_parameter("map", MAP)
	surface.set_shader_parameter("mask", MASK)
	sphere.material = surface
	globe.name = "Globe"
	globe.mesh = sphere
	add_child(globe)
	var stand := MeshInstance3D.new()
	stand.name = "Stand"
	stand.mesh = STAND
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.albedo_color = Color(0.9, 0.9, 0.9)
	paint.roughness = 0.75
	stand.material_override = paint
	add_child(stand)
	pins.transform_format = MultiMesh.TRANSFORM_3D
	# Compatibility reads missing instance colours as black.
	pins.use_colors = true
	pins.use_custom_data = true
	pins.mesh = PIN
	pins.instance_count = COUNTRY_COUNT+1
	for i in pins.instance_count:
		pins.set_instance_color(i, Color.WHITE)
	pins.custom_aabb = AABB(Vector3(-2,-2,-2), Vector3(4,6,4))
	var flags := ShaderMaterial.new()
	flags.shader = preload("res://scripts/ui/event_globe_pin.gdshader")
	flags.set_shader_parameter("flags", FLAGS)
	var markers := MultiMeshInstance3D.new()
	markers.name = "Pins"
	markers.multimesh = pins
	markers.material_override = flags
	markers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(markers)
	reset()

func spin_to(event: int, seed_value := 0) -> void:
	assert(event >= 0 and event < COUNTRY_COUNT)
	shrinking = -1
	if current >= 0 and elapsed >= LAND_TIME:
		shrinking = current
		if not played.has(current):
			played.append(current)
	current = event
	draw_seed = seed_value
	elapsed = 0.0
	# Whatever was on screen joins the drawn motion during the first moments.
	join = turn-turn_at(event, seed_value, 0.0)
	join.x = wrapf(join.x, -PI, PI)
	surface.set_shader_parameter("chosen", float(event))
	surface.set_shader_parameter("pin", direction(event))
	pose()
	set_process(true)

func show_played(events: Array[int]) -> void:
	played = events.duplicate()
	pose()

func reset() -> void:
	played.clear()
	current = -1
	shrinking = -1
	elapsed = TOTAL_TIME
	turn = IDLE
	set_process(false)
	pose()

func _process(delta: float) -> void:
	var before := elapsed
	elapsed = minf(elapsed+delta, TOTAL_TIME)
	pose()
	if elapsed >= TOTAL_TIME:
		set_process(false)
	if before < LAND_TIME and elapsed >= LAND_TIME:
		landed.emit(current)

static func direction(event: int) -> Vector3:
	var place: Vector2 = PLACES[event]
	var lon := deg_to_rad(place.x)
	var lat := deg_to_rad(place.y)
	return Vector3(cos(lat)*sin(lon), sin(lat), cos(lat)*cos(lon))

## Yaw and tilt of the draw at a given time, in radians.
static func turn_at(event: int, seed_value: int, time: float) -> Vector2:
	var random := RandomNumberGenerator.new()
	random.seed = seed_value*COUNTRY_COUNT+event
	var travel := TAU*random.randf_range(3.6, 4.8)
	var sway := random.randf_range(-0.3, 0.4)
	var place: Vector2 = PLACES[event]
	var progress := clampf(time/SPIN_TIME, 0.0, 1.0)
	# Speed rises quickly, then falls with the square of the remaining time.
	const RISE := 0.12
	const FALL := (1.0-RISE)/3.0
	var done := progress*progress/(2.0*RISE)
	if progress > RISE:
		done = RISE*0.5+FALL*(1.0-pow((1.0-progress)/(1.0-RISE), 3.0))
	done /= RISE*0.5+FALL
	var tilt := lerpf(sway, deg_to_rad(place.y)-RAISE, smoothstep(0.3, 1.0, progress))
	return Vector2(-deg_to_rad(place.x)-travel*(1.0-done), tilt)

func pose() -> void:
	var smear := 0.0
	var since := elapsed-LAND_TIME
	var settle := clampf(since/(TOTAL_TIME-LAND_TIME), 0.0, 1.0)
	var hit := current >= 0 and since >= 0.0
	if current >= 0:
		turn = turn_at(current, draw_seed, elapsed)
		smear = (turn.x-turn_at(current, draw_seed, elapsed-1.0/60.0).x)/TAU*0.6
		turn += join*(1.0-smoothstep(0.0, JOIN_TIME, elapsed))
		if hit:
			turn.y += 0.055*sin(settle*TAU*1.5)*pow(1.0-settle, 2.0)
	globe.basis = Basis(Vector3.RIGHT, turn.y)*Basis(Vector3.UP, turn.x)
	surface.set_shader_parameter("smear", smear)
	surface.set_shader_parameter("lit", smoothstep(0.0, 0.16, settle) if hit else 0.0)
	surface.set_shader_parameter("pulse", (0.5+0.5*cos(settle*TAU*2.0))*(1.0-settle) if hit else 0.0)
	surface.set_shader_parameter("wave", settle if hit else 1.0)
	var fall := clampf(1.0+since/DROP_TIME, 0.0, 1.0) if current >= 0 else 0.0
	surface.set_shader_parameter("pin_shadow", fall*fall)

	var count := 0
	for event in played:
		if event == current and hit:
			continue
		var size := PLAYED_SCALE
		if event == shrinking:
			size = lerpf(1.0, PLAYED_SCALE, smoothstep(0.0, 0.35, elapsed))
		place_pin(count, event, Vector3.ONE*size, 0.0, 0.0)
		count += 1
	if fall > 0.0:
		var spring := cos(settle*TAU*2.5)*pow(1.0-settle, 3.0) if hit else -0.35*fall
		var squash := Vector3(1.0+0.30*spring, 1.0-0.36*spring, 1.0+0.30*spring)
		var lean := 0.16*sin(settle*TAU*2.0)*pow(1.0-settle, 2.0) if hit else 0.0
		place_pin(count, current, squash, 1.9*(1.0-fall*fall), lean)
		count += 1
	pins.visible_instance_count = count

# Pins lean out from the surface but their flags always face +Z.
func place_pin(index: int, event: int, size: Vector3, lift: float, lean: float) -> void:
	var base := globe.basis*direction(event)
	var up := (Vector3.UP+base*0.42).normalized().rotated(Vector3.BACK, lean)
	var front := (Vector3.BACK-up*up.z).normalized()
	var frame := Basis(up.cross(front), up, front)
	pins.set_instance_transform(index, Transform3D(frame.scaled_local(size), base+up*lift))
	pins.set_instance_custom_data(index, Color(event, 0, 0))
