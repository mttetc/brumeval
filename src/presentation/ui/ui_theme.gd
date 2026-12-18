class_name UiTheme
extends RefCounted

const GOLD := Color(0.96, 0.82, 0.5)
const GOLD_DIM := Color(0.7, 0.58, 0.36)
const INK := Color(0.055, 0.05, 0.085, 0.92)
const TEXT := Color(0.95, 0.93, 0.88)
const MUTED := Color(0.62, 0.6, 0.66)

const FONTS := {
	"title": {"path": "res://assets/fonts/Cinzel.ttf", "space": 0},
	"body": {"path": "res://assets/fonts/AlegreyaSans-Medium.ttf", "space": 4},
	"bold": {"path": "res://assets/fonts/AlegreyaSans-Bold.ttf", "space": 4},
}

const FRAMES := "res://assets/ui/frames.json"

static var _theme: Theme
static var _frames: Dictionary = {}
static var _fonts: Dictionary = {}


static func font(role: String = "body") -> Font:
	if not _fonts.has(role):
		var spec: Dictionary = FONTS[role]
		var variation := FontVariation.new()
		variation.base_font = load(spec["path"])
		variation.spacing_space = int(spec["space"])
		_fonts[role] = variation
	return _fonts[role]


static func title_font() -> Font:
	return font("title")


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var theme := Theme.new()
	theme.default_font = font("body")
	theme.default_font_size = 28
	theme.set_stylebox("panel", "Panel", ornate("panel", 10.0))
	theme.set_stylebox("panel", "PanelContainer", ornate("panel", 10.0))
	theme.set_color("font_color", "Label", TEXT)
	theme.set_color("font_outline_color", "Label", Color(0.03, 0.02, 0.05))
	theme.set_constant("outline_size", "Label", 4)

	theme.set_stylebox("normal", "Button", button(Color(0.1, 0.09, 0.14, 0.9), GOLD_DIM, 2))
	theme.set_stylebox("hover", "Button", button(Color(0.2, 0.16, 0.12, 0.95), GOLD, 2))
	theme.set_stylebox("focus", "Button", button(Color(0.24, 0.19, 0.12, 0.6), GOLD, 3))
	theme.set_stylebox("pressed", "Button", button(Color(0.34, 0.26, 0.14, 0.95), GOLD, 3))
	theme.set_stylebox("disabled", "Button", button(Color(0.08, 0.08, 0.1, 0.7), Color(0.3, 0.3, 0.33), 2))
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", GOLD)
	theme.set_color("font_focus_color", "Button", GOLD)
	theme.set_color("font_pressed_color", "Button", GOLD)
	theme.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.5))
	theme.set_color("font_outline_color", "Button", Color(0.03, 0.02, 0.05))
	theme.set_constant("outline_size", "Button", 4)

	var field := button(Color(0.04, 0.035, 0.06, 0.95), GOLD_DIM, 2)
	theme.set_stylebox("normal", "LineEdit", field)
	theme.set_stylebox("focus", "LineEdit", button(Color(0.04, 0.035, 0.06, 0.95), GOLD, 3))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("caret_color", "LineEdit", GOLD)
	theme.set_stylebox("panel", "TooltipPanel", ornate("plate", 6.0))
	theme.set_color("font_color", "TooltipLabel", TEXT)
	_theme = theme
	return theme


static func ornate(kind: String, padding: float = 0.0) -> StyleBoxTexture:
	if _frames.is_empty():
		_frames = JSON.parse_string(FileAccess.get_file_as_string(FRAMES))
	var margin := float(_frames[kind]["margin"])
	var style := StyleBoxTexture.new()
	style.texture = load("res://assets/ui/%s.png" % kind)
	style.texture_margin_left = margin
	style.texture_margin_right = margin
	style.texture_margin_top = margin
	style.texture_margin_bottom = margin
	style.set_content_margin_all(margin + padding)
	return style


static func frame(background: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = GOLD_DIM
	style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 10
	style.set_content_margin_all(22)
	style.expand_margin_left = 0
	return style


static func button(background: Color, border: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(2)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


static func heading(text: String, size: int = 40) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", title_font())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_constant_override("outline_size", 8)
	return label


static func text(value: String, size: int = 26, color: Color = TEXT) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label
