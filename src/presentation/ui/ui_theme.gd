class_name UiTheme
extends RefCounted

const TEXT := Color(0.96, 0.95, 0.92)
const MUTED := Color(0.66, 0.66, 0.7)
const FAINT := Color(0.44, 0.44, 0.48)
const INK := Color(0.05, 0.05, 0.07)
const LINE := Color(1.0, 1.0, 1.0, 0.34)
const PANEL := Color(0.025, 0.025, 0.04, 0.76)
const SHADOW := Color(0.0, 0.0, 0.0, 0.85)
const ACCENT := Color(0.46, 0.82, 0.96)
const GOLD := Color(0.96, 0.82, 0.5)
const HP := Color(0.44, 0.8, 0.36)
const HP_LOW := Color(0.94, 0.42, 0.3)
const DANGER := Color(0.88, 0.3, 0.26)
const SHIELD := Color(0.3, 0.5, 0.9)

const FONTS := {
	"title": {"path": "res://assets/fonts/Cinzel.ttf", "space": 0, "glyph": 0},
	"body": {"path": "res://assets/fonts/AlegreyaSans-Medium.ttf", "space": 4, "glyph": 0},
	"bold": {"path": "res://assets/fonts/AlegreyaSans-Bold.ttf", "space": 4, "glyph": 0},
	"numbers": {"path": "res://assets/fonts/AlegreyaSans-Medium.ttf", "space": 4, "glyph": 1},
}

static var _theme: Theme
static var _fonts: Dictionary = {}
static var _textures: Dictionary = {}


static func font(role: String = "body") -> Font:
	if not _fonts.has(role):
		var spec: Dictionary = FONTS[role]
		var variation := FontVariation.new()
		variation.base_font = load(spec["path"])
		variation.spacing_space = int(spec["space"])
		variation.spacing_glyph = int(spec["glyph"])
		_fonts[role] = variation
	return _fonts[role]


static func title_font() -> Font:
	return font("title")


static func smooth(path: String) -> Texture2D:
	if _textures.has(path):
		return _textures[path]
	if not ResourceLoader.exists(path):
		return null
	var image := (load(path) as Texture2D).get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.generate_mipmaps()
	_textures[path] = ImageTexture.create_from_image(image)
	return _textures[path]


static func glyph(id: String) -> Texture2D:
	var texture := smooth("res://assets/ui/glyphs/%s.png" % id)
	return texture if texture != null else smooth("res://assets/ui/glyphs/unknown.png")


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var theme := Theme.new()
	theme.default_font = font("body")
	theme.default_font_size = 26
	theme.set_stylebox("panel", "Panel", plate())
	theme.set_stylebox("panel", "PanelContainer", plate())
	theme.set_color("font_color", "Label", TEXT)
	_shadowed(theme, "Label")

	theme.set_stylebox("normal", "Button", row(false))
	theme.set_stylebox("hover", "Button", row(true))
	theme.set_stylebox("focus", "Button", row(true))
	theme.set_stylebox("pressed", "Button", row(true))
	theme.set_stylebox("disabled", "Button", row(false))
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", INK)
	theme.set_color("font_focus_color", "Button", INK)
	theme.set_color("font_pressed_color", "Button", INK)
	theme.set_color("font_hover_pressed_color", "Button", INK)
	theme.set_color("font_disabled_color", "Button", FAINT)
	theme.set_constant("h_separation", "Button", 12)
	_shadowed(theme, "Button")

	theme.set_stylebox("normal", "LineEdit", plate(8.0))
	var focused := plate(8.0)
	focused.border_color = Color(1, 1, 1, 0.7)
	theme.set_stylebox("focus", "LineEdit", focused)
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("caret_color", "LineEdit", TEXT)
	theme.set_stylebox("panel", "TooltipPanel", plate(10.0))
	theme.set_color("font_color", "TooltipLabel", TEXT)
	_theme = theme
	return theme


static func _shadowed(theme: Theme, type: String) -> void:
	theme.set_color("font_shadow_color", type, SHADOW)
	theme.set_constant("shadow_offset_x", type, 1)
	theme.set_constant("shadow_offset_y", type, 2)
	theme.set_constant("shadow_outline_size", type, 3)
	theme.set_constant("outline_size", type, 0)


static func plate(padding: float = 14.0, background: Color = PANEL) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = LINE
	style.set_border_width_all(1)
	style.set_content_margin_all(padding)
	return style


static func chip() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.02, 0.035, 0.84)
	style.border_color = Color(1, 1, 1, 0.42)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	return style


static func row(selected: bool) -> StyleBox:
	var style: StyleBox
	if selected:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		gradient.colors = PackedColorArray([Color(1, 1, 1, 0.94), Color(0.92, 0.92, 0.9, 0.7), Color(0.85, 0.85, 0.85, 0.08)])
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.width = 256
		texture.height = 4
		var textured := StyleBoxTexture.new()
		textured.texture = texture
		style = textured
	else:
		style = StyleBoxEmpty.new()
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


static func label(value: String, size: int = 26, color: Color = TEXT, role: String = "body") -> Label:
	var result := Label.new()
	result.text = value
	result.add_theme_font_override("font", font(role))
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", color)
	result.add_theme_color_override("font_shadow_color", SHADOW)
	result.add_theme_constant_override("shadow_offset_x", 1)
	result.add_theme_constant_override("shadow_offset_y", 2)
	result.add_theme_constant_override("shadow_outline_size", 3)
	result.add_theme_constant_override("outline_size", 0)
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return result


static func heading(value: String, size: int = 40) -> Label:
	return label(value, size)


static func text(value: String, size: int = 26, color: Color = TEXT) -> Label:
	return label(value, size, color)


static func icon(texture: Texture2D, size: float, tint: Color = Color.WHITE) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.custom_minimum_size = Vector2.ONE * size
	rect.size = Vector2.ONE * size
	rect.modulate = tint
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
