class_name UiBar
extends Control

const TRAIL_DELAY := 0.45
const TRAIL_SPEED := 0.7
const FLASH_GAIN := 0.03
const TRACK := Color(0.0, 0.0, 0.0, 0.6)
const SHIELD_COLOR := Color(0.92, 0.94, 1.0, 0.85)

var ratio: float = 1.0
var fill := Color.WHITE
var segments: int = 0
var _trail: float = 1.0
var _hold: float = 0.0
var _flash: float = 0.0
var _shield: float = 0.0
var _pulse: float = 0.0
var _clock: float = 0.0


func _init(color: Color = UiTheme.HP, height: float = 5.0) -> void:
	fill = color
	custom_minimum_size = Vector2(0.0, height)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_fill(color: Color) -> void:
	if color != fill:
		fill = color
		queue_redraw()


func snap(value: float) -> void:
	ratio = clampf(value, 0.0, 1.0)
	_trail = ratio
	_hold = 0.0
	queue_redraw()


func set_ratio(value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if value < ratio - 0.0001:
		_trail = maxf(_trail, ratio)
		_hold = TRAIL_DELAY
	elif value > ratio + FLASH_GAIN:
		_flash = 1.0
	if value > _trail:
		_trail = value
	if not is_equal_approx(value, ratio):
		ratio = value
		queue_redraw()


func set_shield(value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if not is_equal_approx(value, _shield):
		_shield = value
		queue_redraw()


func set_pulse(value: float) -> void:
	_pulse = value


func _process(delta: float) -> void:
	var busy := _hold > 0.0 or _trail > ratio or _flash > 0.0 or _pulse > 0.0
	if _hold > 0.0:
		_hold -= delta
	elif _trail > ratio:
		_trail = maxf(ratio, _trail - TRAIL_SPEED * delta)
	_flash = maxf(_flash - delta * 3.0, 0.0)
	_clock += delta
	if busy:
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2(-1, -1), Vector2(w + 2, h + 2)), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(Vector2.ZERO, size), TRACK)
	if _trail > ratio:
		draw_rect(Rect2(Vector2(w * ratio, 0), Vector2(w * (_trail - ratio), h)), Color(1.0, 0.96, 0.86, 0.75))
	var color := fill.lerp(Color.WHITE, _flash * 0.6)
	if _pulse > 0.0:
		color = color.lerp(Color.WHITE, (0.5 + 0.5 * sin(_clock * 8.0)) * 0.35 * _pulse)
	var filled := Rect2(Vector2.ZERO, Vector2(w * ratio, h))
	draw_rect(filled, color.darkened(0.12))
	draw_rect(Rect2(Vector2.ZERO, Vector2(w * ratio, ceilf(h * 0.45))), color.lightened(0.22))
	if ratio > 0.0 and ratio < 1.0:
		draw_rect(Rect2(Vector2(w * ratio - 1.0, 0), Vector2(1.0, h)), color.lightened(0.6))
	if _shield > 0.0:
		draw_rect(Rect2(Vector2(0, -2), Vector2(w * _shield, 2)), SHIELD_COLOR)
	for i in range(1, segments):
		draw_rect(Rect2(Vector2(w * i / segments, 0), Vector2(1, h)), Color(0, 0, 0, 0.55))
