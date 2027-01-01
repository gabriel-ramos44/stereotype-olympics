extends RefCounted
## Choices of this computer, kept between games. The defaults leave everything as it was designed.
const SPEED_RANGE := Vector2(0.2, 3.0)
static var path := "user://settings.cfg"
static var volume := 1.0
## Multiplies the mouse movement of every game.
static var mouse_speed := 1.0
static var fullscreen := false
static var loaded := false

static func open() -> void:
	if loaded:
		return
	loaded = true
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	set_volume(float(file.get_value("audio", "volume", volume)))
	set_mouse_speed(float(file.get_value("mouse", "speed", mouse_speed)))
	if file.get_value("window", "fullscreen", false) == true:
		set_fullscreen(true)

static func save() -> void:
	var file := ConfigFile.new()
	file.set_value("audio", "volume", volume)
	file.set_value("mouse", "speed", mouse_speed)
	file.set_value("window", "fullscreen", fullscreen)
	file.save(path)

static func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	AudioServer.set_bus_mute(0, volume <= 0.0)
	if volume > 0.0:
		AudioServer.set_bus_volume_db(0, linear_to_db(volume))

static func set_mouse_speed(value: float) -> void:
	mouse_speed = clampf(value, SPEED_RANGE.x, SPEED_RANGE.y)

static func set_fullscreen(value: bool) -> void:
	fullscreen = value
	# The Game tab of the editor owns its window.
	if DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if value else DisplayServer.WINDOW_MODE_WINDOWED)
