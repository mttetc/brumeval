class_name UiRule
extends Control

var vertical: bool = false
var diamonds: bool = true
var tint := Color(1.0, 1.0, 1.0, 0.42)


func _init(is_vertical: bool = false, with_diamonds: bool = true, length: float = 0.0) -> void:
	vertical = is_vertical
	diamonds = with_diamonds
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(9.0, length) if vertical else Vector2(length, 9.0)
	resized.connect(queue_redraw)


func _draw() -> void:
	var length := size.y if vertical else size.x
	var middle := (size.x if vertical else size.y) * 0.5
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for t in [0.0, 0.18, 0.82, 1.0]:
		var alpha: float = tint.a * (1.0 if t > 0.1 and t < 0.9 else 0.0)
		points.append(Vector2(middle, length * t) if vertical else Vector2(length * t, middle))
		colors.append(Color(tint, alpha))
	for i in points.size() - 1:
		draw_polyline_colors(PackedVector2Array([points[i], points[i + 1]]), PackedColorArray([colors[i], colors[i + 1]]), 1.0, true)
	if diamonds:
		for t in [0.18, 0.82]:
			var at := Vector2(middle, length * t) if vertical else Vector2(length * t, middle)
			_diamond(at, 3.0)


func _diamond(at: Vector2, radius: float) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -radius), at + Vector2(radius, 0), at + Vector2(0, radius), at + Vector2(-radius, 0)]),
		Color(tint, minf(tint.a * 1.6, 1.0)))
