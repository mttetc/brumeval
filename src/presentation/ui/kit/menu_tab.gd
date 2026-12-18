class_name MenuTab
extends Control

signal pressed

const SIZE := Vector2(340, 54)
const POINT := 26.0

var current: bool = false:
	set(value):
		current = value
		_restyle()

var rest_x: float = 0.0
var _label: Label
var _glyph: TextureRect
var _hover: bool = false


func _init(text: String, glyph_id: String) -> void:
	custom_minimum_size = SIZE
	size = SIZE
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_glyph = UiTheme.icon(UiTheme.glyph(glyph_id), 28.0)
	_glyph.position = Vector2(42, (SIZE.y - 28.0) * 0.5)
	add_child(_glyph)
	_label = UiTheme.label(text, 26)
	_label.position = Vector2(82, 0)
	_label.size = Vector2(SIZE.x - 120, SIZE.y)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_label)
	focus_entered.connect(_restyle)
	focus_exited.connect(_restyle)
	mouse_entered.connect(func() -> void:
		_hover = true
		grab_focus()
	)
	mouse_exited.connect(func() -> void:
		_hover = false
		_restyle()
	)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
		accept_event()
	elif event.is_action_pressed("ui_accept"):
		pressed.emit()
		accept_event()


func _restyle() -> void:
	var lit := current or has_focus()
	position.x = rest_x + (18.0 if current else 0.0)
	_label.add_theme_color_override("font_color", UiTheme.TEXT if lit else UiTheme.MUTED)
	_glyph.modulate = Color.WHITE if lit else UiTheme.MUTED
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var shape := PackedVector2Array([Vector2(0, 0), Vector2(w - POINT, 0), Vector2(w, h * 0.5), Vector2(w - POINT, h), Vector2(0, h)])
	var top := Color(0.2, 0.2, 0.22, 0.9) if current else Color(0.08, 0.08, 0.1, 0.84)
	var bottom := Color(0.1, 0.1, 0.12, 0.9) if current else Color(0.03, 0.03, 0.04, 0.84)
	if has_focus() and not current:
		top = Color(0.14, 0.14, 0.16, 0.88)
	draw_polygon(shape, PackedColorArray([top, top, top.lerp(bottom, 0.5), bottom, bottom]))
	draw_line(Vector2(0, 0.5), Vector2(w - POINT, 0.5), Color(1, 1, 1, 0.12), 1.0)
	if current or has_focus():
		var outline := shape.duplicate()
		outline.append(shape[0])
		draw_polyline(outline, Color(1, 1, 1, 0.85 if current else 0.45), 1.5, true)
