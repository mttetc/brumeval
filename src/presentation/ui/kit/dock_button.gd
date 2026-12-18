class_name DockButton
extends Control

signal pressed

const SIZE := Vector2(54, 54)
const GLYPH := 28.0
const CORNER := 8.0

var label: String
var _glyph: TextureRect
var _key: Label
var _hover: bool = false


func _init(entry: Dictionary) -> void:
	label = String(entry["label"])
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_glyph = UiTheme.icon(UiTheme.glyph(String(entry["glyph"])), GLYPH, UiTheme.MUTED)
	_glyph.position = (SIZE - Vector2.ONE * GLYPH) * 0.5 - Vector2(0, 3)
	_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glyph)
	var action := String(entry["action"])
	_key = UiTheme.label(InputSetup.display(String(InputSetup.labels(action)["keyboard"])) if not action.is_empty() else "", 14, UiTheme.MUTED, "bold")
	_key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key.size = Vector2(SIZE.x - 8, 18)
	_key.position = Vector2(4, SIZE.y - 20)
	_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_key)
	mouse_entered.connect(func() -> void: _set_hover(true))
	mouse_exited.connect(func() -> void: _set_hover(false))


func _set_hover(value: bool) -> void:
	_hover = value
	_glyph.modulate = UiTheme.TEXT if value else UiTheme.MUTED
	_key.add_theme_color_override("font_color", UiTheme.GOLD if value else UiTheme.MUTED)
	if value:
		Sfx.play_ui("cursor")
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, SIZE)
	draw_rect(box, Color(0, 0, 0, 0.62 if _hover else 0.5))
	var edge := UiTheme.GOLD if _hover else UiTheme.LINE
	for corner in [Vector2(0, 0), Vector2(SIZE.x, 0), Vector2(0, SIZE.y), SIZE]:
		var dx := CORNER if corner.x == 0.0 else -CORNER
		var dy := CORNER if corner.y == 0.0 else -CORNER
		draw_line(corner, corner + Vector2(dx, 0), edge, 2.0)
		draw_line(corner, corner + Vector2(0, dy), edge, 2.0)
	if _hover:
		draw_rect(box.grow(-1.0), Color(UiTheme.GOLD, 0.35), false, 1.0)
