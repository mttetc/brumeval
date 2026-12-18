class_name Gauge
extends ColorRect

const SHADER := preload("res://src/presentation/ui/gauge.gdshader")
const TRAIL_DELAY := 0.45
const TRAIL_SPEED := 0.7
const FLASH_GAIN := 0.03

var ratio: float = 1.0
var _trail: float = 1.0
var _hold: float = 0.0
var _flash: float = 0.0
var _shader: ShaderMaterial


func _init(fill: Color = Color(0.36, 0.78, 0.38), height: float = 20.0) -> void:
	_shader = ShaderMaterial.new()
	_shader.shader = SHADER
	material = _shader
	color = Color.WHITE
	custom_minimum_size = Vector2(0.0, height)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_fill(fill)
	resized.connect(func() -> void: _shader.set_shader_parameter("size", size))


func set_fill(fill: Color) -> void:
	_shader.set_shader_parameter("fill_color", fill)


func set_look(flow: float, grain: float, ticks: int = 0) -> void:
	_shader.set_shader_parameter("flow", flow)
	_shader.set_shader_parameter("grain", grain)
	_shader.set_shader_parameter("ticks", float(ticks))


func snap(value: float) -> void:
	ratio = clampf(value, 0.0, 1.0)
	_trail = ratio
	_hold = 0.0
	_push()


func set_ratio(value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if value < ratio - 0.0001:
		_trail = maxf(_trail, ratio)
		_hold = TRAIL_DELAY
	elif value > ratio + FLASH_GAIN:
		_flash = 1.0
	if value > _trail:
		_trail = value
	ratio = value
	_push()


func set_shield(value: float) -> void:
	_shader.set_shader_parameter("shield", clampf(value, 0.0, 1.0))


func set_pulse(value: float) -> void:
	_shader.set_shader_parameter("pulse", value)


func _process(delta: float) -> void:
	if _hold > 0.0:
		_hold -= delta
	elif _trail > ratio:
		_trail = maxf(ratio, _trail - TRAIL_SPEED * delta)
	_flash = maxf(_flash - delta * 3.0, 0.0)
	_push()


func _push() -> void:
	_shader.set_shader_parameter("value", ratio)
	_shader.set_shader_parameter("trail", _trail)
	_shader.set_shader_parameter("flash", _flash)
