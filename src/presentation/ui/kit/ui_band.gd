class_name UiBand
extends Control

enum Fade { RIGHT, LEFT, BOTH, NONE }

var fade: Fade = Fade.RIGHT
var color := Color(0.0, 0.0, 0.0, 0.66)
var solid: float = 0.5
var lines: bool = true
var line_color := Color(1.0, 1.0, 1.0, 0.28)


func _init(mode: Fade = Fade.RIGHT, base: Color = Color(0.0, 0.0, 0.0, 0.66), solid_part: float = 0.5, with_lines: bool = true) -> void:
	fade = mode
	color = base
	solid = solid_part
	lines = with_lines
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _stops() -> Array[Vector2]:
	match fade:
		Fade.RIGHT:
			return [Vector2(0.0, 1.0), Vector2(solid, 1.0), Vector2(1.0, 0.0)]
		Fade.LEFT:
			return [Vector2(0.0, 0.0), Vector2(1.0 - solid, 1.0), Vector2(1.0, 1.0)]
		Fade.BOTH:
			return [Vector2(0.0, 0.0), Vector2((1.0 - solid) * 0.5, 1.0), Vector2((1.0 + solid) * 0.5, 1.0), Vector2(1.0, 0.0)]
	return [Vector2(0.0, 1.0), Vector2(1.0, 1.0)]


func _draw() -> void:
	var stops := _stops()
	_strip(stops, 0.0, size.y, color)
	if lines:
		_strip(stops, 0.0, 1.0, line_color)
		_strip(stops, size.y - 1.0, size.y, line_color)


func _strip(stops: Array[Vector2], top: float, bottom: float, tint: Color) -> void:
	for i in stops.size() - 1:
		var a := stops[i]
		var b := stops[i + 1]
		var left := Color(tint, tint.a * a.y)
		var right := Color(tint, tint.a * b.y)
		draw_polygon(PackedVector2Array([Vector2(size.x * a.x, top), Vector2(size.x * b.x, top), Vector2(size.x * b.x, bottom), Vector2(size.x * a.x, bottom)]),
			PackedColorArray([left, right, right, left]))
