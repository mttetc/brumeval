class_name SkillSlot
extends Control

const FRAME := 80.0
const INSET := 4.0
const STRIP := 16.0
const CHIP := 22.0
const KEY_COLOR := Color(0.96, 0.95, 0.9)
const DIM := Color(0.42, 0.42, 0.5)
const EMPTY := Color(1.0, 1.0, 1.0, 0.5)
const REFUSED := Color(1.0, 0.45, 0.38)
const COST := Color(0.98, 0.96, 0.9)
const BACKING := Color(0.0, 0.0, 0.0, 0.55)
const BORDER := Color(1.0, 1.0, 1.0, 0.38)
const CHIP_FILL := Color(0.02, 0.02, 0.035, 0.86)

var action: String = ""
var input_action: String = ""
var keyboard_key: String = ""
var keys_key: String = ""
var pad_key: String = ""
var hold: bool = false
var cost: int = 0
var cost_color := Color.WHITE

var _icon: TextureRect
var _sweep: TextureProgressBar
var _seconds: Label
var _key: Label
var _overlay: Control
var _cost: Label
var _mouse: String = ""
var _empty: bool = false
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

	_icon = UiTheme.icon(null, FRAME - INSET * 2.0)
	_icon.stretch_mode = TextureRect.STRETCH_SCALE
	_icon.position = Vector2(INSET, STRIP + INSET)
	_icon.pivot_offset = _icon.size * 0.5
	add_child(_icon)

	_sweep = TextureProgressBar.new()
	_sweep.position = _icon.position
	_sweep.size = _icon.size
	_sweep.fill_mode = TextureProgressBar.FILL_COUNTER_CLOCKWISE
	_sweep.nine_patch_stretch = true
	_sweep.texture_progress = _white()
	_sweep.tint_progress = Color(0.0, 0.0, 0.02, 0.7)
	_sweep.max_value = 1.0
	_sweep.step = 0.0
	_sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sweep)

	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.size = Vector2(FRAME, FRAME + STRIP)
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)

	_seconds = UiTheme.label("", 30, Color.WHITE, "numbers")
	_seconds.position = _icon.position
	_seconds.size = _icon.size
	_seconds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seconds.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_seconds)

	_key = UiTheme.label("", 16, KEY_COLOR, "bold")
	_key.position = Vector2(1.0, STRIP + 1.0)
	_key.size = Vector2(CHIP, CHIP)
	_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_key)

	_cost = UiTheme.label("", 18, COST, "numbers")
	_cost.position = Vector2(INSET, STRIP + FRAME - INSET - 26.0)
	_cost.size = Vector2(FRAME - INSET * 2.0 - 4.0, 26.0)
	_cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_cost)
	set_process(false)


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
	_cost.add_theme_color_override("font_color", cost_color.lightened(0.35))
	_empty = entry.get("empty", false)
	if _empty:
		modulate = EMPTY
	show_keys("mouse")


func set_icon(texture: Texture2D) -> void:
	if _icon.texture != texture:
		_icon.texture = texture
		pop(1.18)


func show_keys(mode: String) -> void:
	var text: String = {"pad": pad_key, "keys": keys_key}.get(mode, keyboard_key)
	_mouse = text if text.begins_with("mouse_") else ""
	_key.text = "" if not _mouse.is_empty() else text
	var width := maxf(CHIP, _key.get_minimum_size().x + 8.0) if not text.is_empty() else 0.0
	_key.size.x = width
	_overlay.queue_redraw()


func _chip_rect() -> Rect2:
	if _key.text.is_empty() and _mouse.is_empty():
		return Rect2()
	return Rect2(Vector2(1.0, STRIP + 1.0), Vector2(maxf(CHIP, _key.size.x), CHIP))


func _draw_overlay() -> void:
	var box := Rect2(Vector2(0, STRIP), Vector2(FRAME, FRAME))
	_overlay.draw_rect(box, Color(0, 0, 0, 0.7), false, 1.0)
	_overlay.draw_rect(box.grow(-1.0), BORDER, false, 1.0)
	var chip := _chip_rect()
	if chip.has_area():
		_overlay.draw_rect(chip, CHIP_FILL)
		_overlay.draw_rect(chip, Color(1, 1, 1, 0.3), false, 1.0)
		if not _mouse.is_empty():
			_draw_mouse(chip, _mouse == "mouse_left")
		if hold:
			var center := chip.get_center()
			_overlay.draw_arc(center, CHIP * 0.5 + 3.0, -PI * 0.5, PI, 24, Color(1.0, 0.86, 0.5, 0.95), 2.0, true)


func _draw_mouse(chip: Rect2, left: bool) -> void:
	var body := Rect2(chip.get_center() - Vector2(5.5, 8.0), Vector2(11.0, 16.0))
	_overlay.draw_rect(body, Color(0.92, 0.92, 0.9), false, 1.5)
	var half := Rect2(body.position + Vector2(0.0 if left else 5.5, 0.0), Vector2(5.5, 6.5))
	_overlay.draw_rect(half, Color(1.0, 0.8, 0.36))
	_overlay.draw_line(body.position + Vector2(0, 6.5), body.position + Vector2(11, 6.5), Color(0.92, 0.92, 0.9), 1.0)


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
	_cost.add_theme_color_override("font_color", cost_color.lightened(0.35) if affordable else REFUSED)


func set_indicators(dots: Array[Color], meter: float, meter_color: Color, glow: Color) -> void:
	var changed := dots != _dots or not is_equal_approx(meter, _meter) or meter_color != _meter_color or glow != _glow
	_dots = dots
	_meter = meter
	_meter_color = meter_color
	_glow = glow
	set_process(_glow.a > 0.0)
	if changed:
		queue_redraw()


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
	var box := Rect2(Vector2(0, STRIP), Vector2(FRAME, FRAME))
	if _glow.a > 0.0:
		var pulse := 0.6 + 0.4 * sin(_clock * 6.0)
		for ring in 4:
			var grow := 2.0 + ring * 2.5
			draw_rect(box.grow(grow), Color(_glow, _glow.a * pulse * (0.4 - ring * 0.09)), false, 2.5)
	draw_rect(box, BACKING)
	if not _dots.is_empty():
		var step := 14.0
		var start := FRAME * 0.5 - step * (_dots.size() - 1) * 0.5
		for i in _dots.size():
			_pip(Vector2(start + step * i, STRIP * 0.5 - 1.0), _dots[i])
	if _meter > 0.0:
		var back := Rect2(Vector2(INSET, STRIP - 8.0), Vector2(FRAME - INSET * 2.0, 4.0))
		draw_rect(back.grow(1.0), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(back.position, Vector2(back.size.x * clampf(_meter, 0.0, 1.0), back.size.y)), _meter_color)


func _pip(center: Vector2, color: Color) -> void:
	if color.a <= 0.0:
		draw_circle(center, 4.0, Color(0, 0, 0, 0.6))
		draw_arc(center, 4.0, 0.0, TAU, 16, Color(1, 1, 1, 0.3), 1.0, true)
		return
	draw_circle(center, 7.5, Color(color, 0.22))
	draw_circle(center, 4.5, color)
	draw_circle(center + Vector2(-1.2, -1.2), 1.7, Color(1, 1, 1, 0.9))


func _ready_flash() -> void:
	pop(1.12)
	var tween := _icon.create_tween()
	_icon.self_modulate = Color(1.9, 1.9, 1.9)
	tween.tween_property(_icon, "self_modulate", Color.WHITE, 0.25)


static var _white_texture: Texture2D


static func _white() -> Texture2D:
	if _white_texture == null:
		var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
		image.fill(Color.WHITE)
		_white_texture = ImageTexture.create_from_image(image)
	return _white_texture
