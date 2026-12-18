class_name MenuPage
extends Control

signal changed

const WIDTH := 1040.0
const HEIGHT := 820.0
const STAT_LABELS := "res://content/stat_labels.json"

static var _stat_labels: Dictionary = {}

var hero: Hero


func _init() -> void:
	size = Vector2(WIDTH, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open(current: Hero) -> void:
	hero = current
	for child in get_children():
		remove_child(child)
		child.queue_free()
	build()


func build() -> void:
	pass


func wide() -> bool:
	return false


func help() -> String:
	return ""


func focus_first() -> void:
	pass


static func stat_label(key: String) -> Dictionary:
	if _stat_labels.is_empty():
		_stat_labels = JSON.parse_string(FileAccess.get_file_as_string(STAT_LABELS))
	return _stat_labels.get(key, {"name": key, "glyph": "unknown"})


static func stat_text(key: String, value: float) -> String:
	if stat_label(key).get("percent", false):
		return "%d %%" % int(round(value * 100.0))
	return str(int(round(value)))


static func section(text: String, width: float = WIDTH) -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = Vector2(width, 36)
	holder.size = holder.custom_minimum_size
	var fill := ColorRect.new()
	fill.color = Color(0.0, 0.0, 0.0, 0.55)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(fill)
	var label := UiTheme.label(text, 20, UiTheme.MUTED)
	label.position = Vector2(14, 5)
	holder.add_child(label)
	return holder


static func stat_row(key: String, value: float, width: float, name_override: String = "") -> Control:
	var row := Control.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.custom_minimum_size = Vector2(width, 40)
	var spec := stat_label(key)
	var glyph := UiTheme.icon(UiTheme.glyph(spec["glyph"]), 28.0)
	glyph.position = Vector2(10, 6)
	row.add_child(glyph)
	var name := UiTheme.label(name_override if not name_override.is_empty() else String(spec["name"]), 25)
	name.position = Vector2(52, 2)
	row.add_child(name)
	var number := UiTheme.label(stat_text(key, value), 26, UiTheme.TEXT, "numbers")
	number.position = Vector2(0, 2)
	number.size = Vector2(width - 16, 36)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(number)
	return row
