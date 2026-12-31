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
var first: Button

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

## Everyone marks Ready, the host included. Start only appears for the host once it can begin.
func setup(room_code: String, is_host: bool, is_ready: bool, all_ready := false) -> void:
	local_ready = is_ready
	code.text = room_code
	if list:
		list.queue_free()
		glow.queue_free()
	list = List.new()
	list.position = Vector2(48,122)
	add_child(list)
	var can_start := is_host and all_ready
	var entries := [tr("Not Ready") if is_ready else tr("Ready"),tr("Copy Code"),tr("Leave Room")]
	if can_start:
		entries.push_front(tr("Start"))
	var buttons := list.build(entries,30,true)
	glow = List.wash(list.bounds().expand(Vector2(54,20)).grow_individual(0,0,110,-20))
	add_child(glow)
	move_child(glow,0)
	if can_start:
		buttons[0].pressed.connect(start_requested.emit)
	buttons[-3].pressed.connect(func(): ready_requested.emit(not local_ready))
	buttons[-2].pressed.connect(func(): DisplayServer.clipboard_set(code.text))
	buttons[-1].pressed.connect(leave_requested.emit)
	first = buttons[0]
	if is_visible_in_tree():
		focus_first()

func focus_first() -> void:
	first.grab_focus()
