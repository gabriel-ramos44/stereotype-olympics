extends RefCounted

const INK := Color("23455c")
const BLUE := Color("208fca")
const CORAL := Color("dc765c")
const PALE := Color("d9ecf5")
const UI := "res://assets/kenney_ui-pack/PNG/Blue/Default/"
const PROMPTS := "res://assets/kenney_input-prompts_1.5/Keyboard & Mouse/Default/"

static func panel(border := Color("8cc8e5"), opacity := 0.5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.84, 0.95, 1.0, opacity)
	border.a = 0.55
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.set_content_margin_all(16)
	style.shadow_color = Color(0.12, 0.27, 0.36, 0.15)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 3)
	return style

static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 18
	theme.set_color("font_color", "Label", INK)
	theme.set_color("font_color", "Button", INK)
	theme.set_stylebox("panel", "PanelContainer", panel())
	var button := StyleBoxTexture.new()
	button.texture = load(UI + "button_rectangle_flat.png")
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		button.set_texture_margin(side, 10)
		button.set_content_margin(side, 14)
	theme.set_stylebox("normal", "Button", button)
	theme.set_stylebox("hover", "Button", panel(BLUE))
	theme.set_stylebox("pressed", "Button", panel(INK))
	theme.set_stylebox("focus", "Button", panel(BLUE, 0.2))
	var track := StyleBoxFlat.new()
	track.bg_color = PALE
	track.set_corner_radius_all(5)
	theme.set_stylebox("background", "ProgressBar", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = BLUE
	fill.set_corner_radius_all(5)
	theme.set_stylebox("fill", "ProgressBar", fill)
	return theme



static func glass() -> StyleBoxFlat:
	var style := panel(Color(0.7, 0.91, 1, 0.5), 0.22)
	style.set_corner_radius_all(28)
	style.shadow_size = 3
	return style

static func glass_shine() -> StyleBoxFlat:
	var style := panel(Color(1, 1, 1, 0), 0.12)
	style.set_border_width_all(0)
	style.set_corner_radius_all(22)
	return style
