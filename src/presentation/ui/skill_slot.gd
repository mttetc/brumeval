## Un emplacement de la barre de compétences : cadre doré, icône, touche, coût,
## recharge en balayage, et une bande d'indicateurs au-dessus du cadre (crans de
## charge, runes, Élan).
##
## Mesures en pixels de la base 1080p : l'art est affiché à 2 pixels d'écran par
## pixel (cadre de 40 px d'art = 80, icône de 32 = 64).
class_name SkillSlot
extends Control

const FRAME := 80.0
const INSET := 8.0
const STRIP := 16.0
const KEY_COLOR := Color(0.98, 0.86, 0.55)
const DIM := Color(0.42, 0.42, 0.5)
const EMPTY := Color(1.0, 1.0, 1.0, 0.45)
const REFUSED := Color(1.0, 0.45, 0.38)
const COST := Color(0.98, 0.95, 0.86)

var action: String = ""
## L'action dont l'appui fait réagir l'emplacement (vide : aucune).
var input_action: String = ""
var keyboard_key: String = ""
var keys_key: String = ""
var pad_key: String = ""
## Coup à maintenir : un anneau entoure la touche, comme les invites « maintenir ».
var hold: bool = false
var cost: int = 0
var cost_color := Color.WHITE

var _icon: TextureRect
var _sweep: TextureProgressBar
var _seconds: Label
var _key: Label
var _glyph: TextureRect
var _hold_mark: Control
var _cost: Label
var _cooling: bool = false
var _affordable: bool = true
var _dots: Array[Color] = []
var _meter: float = 0.0
var _meter_color := Color.WHITE
var _glow := Color(0, 0, 0, 0)
var _clock: float = 0.0


func _init() -> void:
	custom_minimum_size = Vector2(FRAME, FRAME + STRIP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_icon = _picture(null, Vector2(INSET, STRIP + INSET), Vector2(FRAME - INSET * 2.0, FRAME - INSET * 2.0))
	_icon.pivot_offset = _icon.size * 0.5
	add_child(_icon)

	_sweep = TextureProgressBar.new()
	_sweep.position = _icon.position
	_sweep.size = _icon.size
	_sweep.fill_mode = TextureProgressBar.FILL_COUNTER_CLOCKWISE
	_sweep.nine_patch_stretch = true
	_sweep.texture_progress = _white()
	_sweep.tint_progress = Color(0.02, 0.02, 0.05, 0.68)
	_sweep.max_value = 1.0
	_sweep.step = 0.0
	_sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sweep)

	add_child(_picture(SkillIcons.frame(), Vector2(0, STRIP), Vector2(FRAME, FRAME)))

	_seconds = _label(30, Color(1, 1, 1))
	_seconds.position = _icon.position
	_seconds.size = _icon.size
	_seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_seconds)

	_key = _label(20, KEY_COLOR)
	_key.position = Vector2(INSET - 1.0, STRIP + INSET - 6.0)
	add_child(_key)
	_glyph = _picture(null, Vector2(INSET + 1.0, STRIP + INSET + 1.0), Vector2(18, 22))
	add_child(_glyph)
	_hold_mark = Control.new()
	_hold_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hold_mark.size = Vector2(FRAME, FRAME + STRIP)
	_hold_mark.draw.connect(_draw_hold)
	add_child(_hold_mark)

	_cost = _label(20, Color.WHITE)
	_cost.position = Vector2(INSET, STRIP + FRAME - INSET - 26.0)
	_cost.size = Vector2(FRAME - INSET * 2.0 - 1.0, 26.0)
	_cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_cost)
	set_process(false)


## entry : action, input (l'action qui fait réagir l'emplacement, par défaut action),
## icon (Texture2D), keyboard (avec la souris : "mouse_left", "mouse_right" ou texte),
## keys (au clavier seul, par défaut keyboard), pad (texte), hold (coup à maintenir),
## cost (entier, 0 = rien), cost_color (couleur de la ressource : elle teinte le contour
## du coût ; un coût hors de portée passe en rouge et l'icône s'assombrit).
func setup(entry: Dictionary) -> void:
	action = entry.get("action", "")
	input_action = entry.get("input", action)
	keyboard_key = entry.get("keyboard", "")
	keys_key = entry.get("keys", keyboard_key)
	pad_key = entry.get("pad", "")
	hold = entry.get("hold", false)
	cost = entry.get("cost", 0)
	cost_color = entry.get("cost_color", Color.WHITE)
	_icon.texture = entry.get("icon")
	_cost.text = str(cost) if cost > 0 else ""
	_cost.add_theme_color_override("font_color", COST)
	_cost.add_theme_color_override("font_outline_color", cost_color.darkened(0.55))
	if entry.get("empty", false):
		modulate = EMPTY
	show_keys("mouse")


func set_icon(texture: Texture2D) -> void:
	if _icon.texture != texture:
		_icon.texture = texture
		pop(1.18)


## Touches affichées : clavier et souris, ou manette.
## mode : "mouse" (clavier et souris), "keys" (clavier seul) ou "pad" (manette).
func show_keys(mode: String) -> void:
	var text: String = {"pad": pad_key, "keys": keys_key}.get(mode, keyboard_key)
	var mouse := text.begins_with("mouse_")
	_glyph.visible = mouse
	_glyph.texture = SkillIcons.mouse(text == "mouse_left") if mouse else null
	_key.text = "" if mouse else text
	_hold_mark.queue_redraw()


## Anneau aux trois quarts autour de la touche : « maintenir ».
func _draw_hold() -> void:
	if not hold:
		return
	var center: Vector2
	if _glyph.visible:
		center = _glyph.position + _glyph.size * 0.5
	else:
		center = _key.position + _key.get_minimum_size() * 0.5
	var radius := 15.0
	_hold_mark.draw_arc(center, radius, 0.0, TAU, 32, Color(0.04, 0.03, 0.06, 0.85), 5.0, true)
	_hold_mark.draw_arc(center, radius, -PI * 0.5, PI, 28, KEY_COLOR, 2.5, true)


## Recharge : secondes restantes sur la durée totale.
func set_cooldown(left: float, total: float) -> void:
	var cooling := left > 0.0 and total > 0.0
	_sweep.value = clampf(left / total, 0.0, 1.0) if cooling else 0.0
	_seconds.text = str(ceili(left)) if cooling and left >= 1.0 else ""
	if _cooling and not cooling:
		_ready_flash()
	_cooling = cooling


func set_affordable(affordable: bool) -> void:
	if affordable == _affordable:
		return
	_affordable = affordable
	_icon.modulate = Color.WHITE if affordable else DIM
	_cost.add_theme_color_override("font_color", COST if affordable else REFUSED)
	_cost.add_theme_color_override("font_outline_color", cost_color.darkened(0.55) if affordable else Color(0.04, 0.03, 0.07))


## Bande au-dessus du cadre : pastilles (couleur alpha 0 = éteinte), jauge 0..1,
## et halo autour du cadre (alpha 0 = aucun).
func set_indicators(dots: Array[Color], meter: float, meter_color: Color, glow: Color) -> void:
	var changed := dots != _dots or not is_equal_approx(meter, _meter) or meter_color != _meter_color or glow != _glow
	_dots = dots
	_meter = meter
	_meter_color = meter_color
	_glow = glow
	set_process(_glow.a > 0.0)
	if changed:
		queue_redraw()


## Touche pressée : l'icône s'enfonce un instant.
func press() -> void:
	pop(0.9)


func pop(scale_to: float) -> void:
	var tween := _icon.create_tween()
	_icon.scale = Vector2.ONE * scale_to
	tween.tween_property(_icon, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_clock += delta
	if _glow.a > 0.0:
		queue_redraw()


func _draw() -> void:
	if _glow.a > 0.0:
		var pulse := 0.55 + 0.45 * sin(_clock * 7.0)
		for ring in 3:
			var grow := 2.0 + ring * 3.0
			var rect := Rect2(Vector2(-grow, STRIP - grow), Vector2(FRAME + grow * 2.0, FRAME + grow * 2.0))
			draw_rect(rect, Color(_glow, _glow.a * pulse * (0.55 - ring * 0.15)), false, 3.0)
	if not _dots.is_empty():
		var step := 14.0
		var start := FRAME * 0.5 - step * (_dots.size() - 1) * 0.5
		for i in _dots.size():
			_diamond(Vector2(start + step * i, STRIP * 0.5 - 1.0), 5.0, _dots[i])
	if _meter > 0.0:
		var back := Rect2(Vector2(INSET, STRIP - 9.0), Vector2(FRAME - INSET * 2.0, 6.0))
		draw_rect(back.grow(1.0), Color(0.05, 0.04, 0.08, 0.9))
		draw_rect(Rect2(back.position, Vector2(back.size.x * clampf(_meter, 0.0, 1.0), back.size.y)), _meter_color)


func _diamond(center: Vector2, radius: float, color: Color) -> void:
	var outline := PackedVector2Array([center + Vector2(0, -radius - 1.5), center + Vector2(radius + 1.5, 0),
		center + Vector2(0, radius + 1.5), center + Vector2(-radius - 1.5, 0)])
	draw_colored_polygon(outline, Color(0.06, 0.05, 0.09, 0.95))
	var fill := color if color.a > 0.0 else Color(0.24, 0.21, 0.28)
	var inner := PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0),
		center + Vector2(0, radius), center + Vector2(-radius, 0)])
	draw_colored_polygon(inner, fill)
	if color.a > 0.0:
		draw_colored_polygon(PackedVector2Array([center + Vector2(-1, -radius + 1.5), center + Vector2(1.5, -radius + 4),
			center + Vector2(-1, -1)]), fill.lightened(0.5))


func _ready_flash() -> void:
	pop(1.12)
	var tween := _icon.create_tween()
	_icon.self_modulate = Color(1.9, 1.9, 1.9)
	tween.tween_property(_icon, "self_modulate", Color.WHITE, 0.25)


## Image en pixel art à taille fixe. Le mode d'expansion passe avant la taille :
## sinon la taille minimale reste celle de la texture.
func _picture(texture: Texture2D, at: Vector2, size_px: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture = texture
	rect.position = at
	rect.size = size_px
	return rect


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", Fx.font())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.07))
	label.add_theme_constant_override("outline_size", 7)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static var _white_texture: Texture2D


static func _white() -> Texture2D:
	if _white_texture == null:
		var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_white_texture = ImageTexture.create_from_image(image)
	return _white_texture
