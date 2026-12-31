extends CanvasLayer
## Esc pause for the practice games that have none of their own. The whole tree stops behind it.
const Sports = preload("res://scripts/ui/sports_theme.gd")
const Sidebar = preload("res://scripts/ui/match_sidebar.gd")
signal opened
var arena: Node
var restart: Callable
## Tells whether the match can be paused at this moment.
var available: Callable
var sidebar := Sidebar.new()
var mouse_mode := Input.MOUSE_MODE_VISIBLE

static func attach(match_scene: Node, on_restart: Callable, can_pause: Callable, notes: String) -> CanvasLayer:
	var screen := new()
	screen.arena = match_scene
	screen.restart = on_restart
	screen.available = can_pause
	match_scene.add_child(screen)
	screen.sidebar.setup(screen.tr("Paused"),[[screen.tr("Resume"),screen.close],[screen.tr("Restart"),screen.start_over],[screen.tr("Main Menu"),Sports.open_main_menu.bind(screen)]],notes)
	return screen

func _init() -> void:
	layer = 21
	process_mode = PROCESS_MODE_ALWAYS
	sidebar.theme = Sports.festival_theme()
	add_child(sidebar)

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE):
		return
	if sidebar.visible:
		close()
	elif not get_tree().paused and arena.can_process() and available.call():
		open()
	else:
		return
	get_viewport().set_input_as_handled()

func open() -> void:
	mouse_mode = Input.mouse_mode
	opened.emit()
	get_tree().paused = true
	arena.hud.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sidebar.open()

func close() -> void:
	sidebar.close()
	arena.hud.show()
	get_tree().paused = false
	Input.mouse_mode = mouse_mode

func start_over() -> void:
	close()
	restart.call()

func _exit_tree() -> void:
	if sidebar.visible:
		get_tree().paused = false
