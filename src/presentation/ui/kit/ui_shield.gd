class_name UiShield
extends HBoxContainer

const BADGE := 30.0
const CHIP := 26.0
const ELEMENT_TINT := {
	"fire": Color(1.0, 0.55, 0.32),
	"ice": Color(0.62, 0.86, 1.0),
	"wind": Color(0.6, 1.0, 0.76),
	"lightning": Color(1.0, 0.9, 0.42),
	"light": Color(1.0, 0.95, 0.72),
	"dark": Color(0.8, 0.6, 1.0),
}

var _key: String = ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 3)
	alignment = BoxContainer.ALIGNMENT_BEGIN


func show_shield(shield: BreakShield) -> void:
	var wanted: Array[String] = []
	if not shield.is_broken():
		for weakness in shield.weaknesses:
			wanted.append(weakness if weakness in shield.revealed else "unknown")
	var key := "%s|%d|%s" % [",".join(wanted), shield.points, shield.is_broken()]
	if key == _key:
		return
	_key = key
	for child in get_children():
		child.queue_free()
	add_child(Badge.new(shield.points, shield.is_broken()))
	for id in wanted:
		add_child(_chip(id))


func _chip(id: String) -> Control:
	var chip := Panel.new()
	chip.custom_minimum_size = Vector2.ONE * CHIP
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_stylebox_override("panel", UiTheme.chip())
	var tint: Color = ELEMENT_TINT.get(id, UiTheme.MUTED if id == "unknown" else Color.WHITE)
	var glyph := UiTheme.icon(UiTheme.glyph(id), CHIP - 6.0, tint)
	glyph.position = Vector2(3, 3)
	chip.add_child(glyph)
	return chip


class Badge extends Control:
	var points: int
	var broken: bool
	var _label: Label

	func _init(value: int, is_broken: bool) -> void:
		points = value
		broken = is_broken
		custom_minimum_size = Vector2(BADGE - 4.0, BADGE)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label = UiTheme.label("" if broken else str(points), 17, Color.WHITE, "bold")
		_label.size = custom_minimum_size - Vector2(0, 4)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_label)

	func _draw() -> void:
		var w := custom_minimum_size.x
		var h := custom_minimum_size.y
		var outline := PackedVector2Array([Vector2(0, 2), Vector2(w * 0.5, 0), Vector2(w, 2), Vector2(w, h * 0.5),
			Vector2(w * 0.5, h), Vector2(0, h * 0.5)])
		var inner := PackedVector2Array()
		var center := Vector2(w * 0.5, h * 0.45)
		for point in outline:
			inner.append(center + (point - center) * 0.8)
		var fill := Color(0.36, 0.36, 0.4) if broken else UiTheme.SHIELD
		draw_colored_polygon(outline, Color(0.92, 0.95, 1.0))
		draw_colored_polygon(inner, fill)
		draw_colored_polygon(PackedVector2Array([inner[0], inner[1], inner[2], center]), Color(fill.lightened(0.25), 0.9))
		if broken:
			draw_line(Vector2(w * 0.3, h * 0.3), Vector2(w * 0.7, h * 0.66), Color.WHITE, 2.5, true)
			draw_line(Vector2(w * 0.7, h * 0.3), Vector2(w * 0.3, h * 0.66), Color.WHITE, 2.5, true)
