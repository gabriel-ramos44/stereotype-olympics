extends Control
## Private room overlay. The stage shows the players; this only holds the code and the actions.
signal start_requested
signal ready_requested(value: bool)
signal leave_requested

const Sports = preload("res://scripts/ui/sports_theme.gd")
const List = preload("res://scripts/ui/festival_list.gd")

var code := Label.new()
var list: List
var glow: TextureRect
var local_ready := false

func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var caption := Label.new()
	caption.text = tr("Room Code")
	caption.position = Vector2(54,20)
	Sports.heading(caption,24,true)
	add_child(caption)
	code.position = Vector2(54,42)
	code.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	Sports.heading(code,56)
	add_child(code)

func setup(room_code: String, is_host: bool, is_ready: bool) -> void:
	local_ready = is_ready
	code.text = room_code
	if list:
		list.queue_free()
		glow.queue_free()
	list = List.new()
	list.position = Vector2(48,122)
	add_child(list)
	var main := tr("Start") if is_host else tr("Not Ready") if is_ready else tr("Ready")
	var buttons := list.build([main,tr("Copy Code"),tr("Leave Room")],30,true)
	glow = List.wash(list.bounds().expand(Vector2(54,20)).grow_individual(0,0,110,-20))
	add_child(glow)
	move_child(glow,0)
	buttons[0].pressed.connect(func():
		if is_host:
			start_requested.emit()
		else:
			ready_requested.emit(not local_ready))
	buttons[1].pressed.connect(func(): DisplayServer.clipboard_set(code.text))
	buttons[2].pressed.connect(leave_requested.emit)
	buttons[0].grab_focus()
