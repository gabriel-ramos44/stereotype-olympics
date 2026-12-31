extends RefCounted

const DISPLAY = preload("res://addons/phantom_camera/fonts/Nunito-Black.ttf")

const FESTIVAL_CREAM := Color("fff5e6")
const FESTIVAL_INK := Color("192c46")
const FESTIVAL_CORAL := Color("ff6554")
const FESTIVAL_TEAL := Color("16877f")
const INK := FESTIVAL_INK
const BLUE := FESTIVAL_TEAL
const CORAL := FESTIVAL_CORAL
const PALE := FESTIVAL_CREAM
const PROMPTS := "res://assets/kenney_input-prompts_1.5/Keyboard & Mouse/Default/"

static func stripes() -> Control:
	var mark := Control.new()
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.custom_minimum_size = Vector2(90, 9)
	mark.draw.connect(func():
		var x := 4
		for color in [FESTIVAL_TEAL, Color("ffd35a"), FESTIVAL_CORAL]:
			mark.draw_colored_polygon(PackedVector2Array([
				Vector2(x, 0), Vector2(x+26, 0), Vector2(x+22, 9), Vector2(x-4, 9)
			]), color)
			x += 29)
	return mark

static func festival_panel(color := FESTIVAL_CREAM, radius := 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(24)
	style.shadow_color = Color(0.04, 0.09, 0.16, 0.22)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 4)
	return style

static func compact_panel() -> StyleBoxFlat:
	var style := festival_panel(FESTIVAL_CREAM, 14)
	style.set_content_margin_all(10)
	return style

static func heading(item: Label, font_size := 34, eyebrow := false) -> void:
	item.add_theme_font_override("font", DISPLAY)
	item.add_theme_font_size_override("font_size", font_size)
	item.add_theme_color_override("font_color", FESTIVAL_TEAL if eyebrow else FESTIVAL_INK)

# Add before the card, so all input is intercepted behind the dialog.
static func backdrop(parent: Control) -> ColorRect:
	var scrim := ColorRect.new()
	parent.add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.04, 0.09, 0.17, 0.65)
	return scrim

## Offline matches return to the title from their pause and result.
static func open_main_menu(from: Node) -> void:
	from.get_tree().paused = false
	from.get_tree().change_scene_to_file("res://scenes/multiplayer.tscn")

static func festival_theme() -> Theme:
	var theme := Theme.new()
	theme.set_font("font", "Button", DISPLAY)
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", FESTIVAL_INK)
	theme.set_stylebox("panel", "PanelContainer", festival_panel())
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var color := FESTIVAL_CORAL
		if state == "hover": color = Color("ff7b6c")
		if state in ["pressed", "hover_pressed"]: color = Color("da493b")
		if state == "disabled": color = Color("c4b9af")
		var style := festival_panel(color, 7)
		style.shadow_size = 0
		style.set_content_margin_all(12)
		theme.set_stylebox(state, "Button", style)
		theme.set_color("font_color" if state == "normal" else "font_%s_color" % state, "Button", FESTIVAL_INK)
		var toggle := festival_panel(Color("e9e2d7") if state in ["hover", "hover_pressed"] else Color.TRANSPARENT, 10)
		toggle.shadow_size = 0
		toggle.set_content_margin_all(10)
		theme.set_stylebox(state, "CheckButton", toggle)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(state, "CheckButton", FESTIVAL_INK)
		theme.set_color(state, "Button", FESTIVAL_INK)
	theme.set_color("button_checked_color", "CheckButton", FESTIVAL_TEAL)
	theme.set_color("button_unchecked_color", "CheckButton", Color("897b70"))
	var focus := festival_panel(Color.TRANSPARENT, 7)
	focus.set_border_width_all(3)
	focus.border_color = FESTIVAL_INK
	focus.shadow_size = 0
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("focus", "CheckButton", focus)
	return theme

static func make_theme() -> Theme:
	return festival_theme()
